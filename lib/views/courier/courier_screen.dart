import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_exception.dart';
import '../../models/courier_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/app_fonts.dart';
import '../../utils/guest_gate.dart';
import '../../utils/toast_helper.dart';
import '../../widgets/app_back_button.dart';
import 'courier_booking_success_screen.dart';
import 'courier_select_recipient_location_screen.dart';

/// Courier with city-based dispatch (API §6.63).
///
/// Opens on "Appel direct": the customer picks Moto or Car and calls their
/// city's dispatcher, who takes the addresses by phone. The order is logged
/// on the server before the dialer opens. "Sur la carte" places the trip on
/// the map with the city's prices for both vehicles.
///
/// The city comes from GPS (nearest active city), else the last-used city,
/// else the customer picks it. Layout follows the client's mock-ups of 8 Dec
/// 2026 (no Figma frame yet; noted in docs/HANDOVER.md).
class CourierScreen extends StatefulWidget {
  const CourierScreen({super.key});

  @override
  State<CourierScreen> createState() => _CourierScreenState();
}

const _orange = Color(0xFFFF6A13);
const _orangeSoft = Color(0xFFFFF3EA);
const _ink = Color(0xFF1F2430);
const _muted = Color(0xFF6B7280);
const _line = Color(0xFFE3E6EA);
const _blue = Color(0xFF2F80ED);
const _red = Color(0xFFEF4444);
const _lastCityKey = 'courier_last_city_id';

class _CourierScreenState extends State<CourierScreen> {
  final _courier = Get.find<CourierRepository>();

  int _tab = 0; // 0 Appel direct (default), 1 Sur la carte
  String _vehicle = 'moto';

  List<CourierCity> _cities = const [];
  CourierCity? _city;
  bool _loadingCities = true;
  bool _citiesFailed = false;

  _Stop? _pickup;
  _Stop? _dropoff;
  CourierCityQuote? _quote;
  bool _quoteLoading = false;
  String? _quoteError;
  int _quoteRequest = 0;

  bool _calling = false;
  DateTime? _lastCallAt;
  bool _submitting = false;

  GoogleMapController? _map;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }

  String get _lang => apiLanguageCode();

  // ---- City -------------------------------------------------------------

  Future<void> _loadCities() async {
    setState(() {
      _loadingCities = true;
      _citiesFailed = false;
    });
    final position = await _currentPosition();
    int? lastCityId;
    try {
      lastCityId = (await SharedPreferences.getInstance()).getInt(_lastCityKey);
    } catch (_) {}
    try {
      final result = await _courier.cities(
        language: _lang,
        latitude: position?.latitude,
        longitude: position?.longitude,
      );
      if (!mounted) return;
      CourierCity? byId(int? id) =>
          result.cities.firstWhereOrNull((city) => city.id == id);
      final city =
          byId(result.detectedCityId) ??
          byId(lastCityId) ??
          (result.cities.length == 1 ? result.cities.first : null);
      setState(() {
        _cities = result.cities;
        _loadingCities = false;
      });
      if (city != null) {
        _setCity(city);
      } else if (result.cities.isNotEmpty) {
        // Detection failed and no city used before: ask.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _openCityPicker(explain: true),
        );
      }
    } on ApiException catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingCities = false;
        _citiesFailed = true;
      });
    }
  }

  /// GPS position, or null when location is off or permission is denied.
  Future<Position?> _currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return await Geolocator.getLastKnownPosition();
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: const Duration(seconds: 8),
      );
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  void _setCity(CourierCity city) {
    setState(() => _city = city);
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setInt(_lastCityKey, city.id))
        .catchError((_) => false);
    // A new city has its own prices (and service area).
    _loadQuote();
    _fitMap();
  }

  Future<void> _openCityPicker({bool explain = false}) async {
    if (_cities.isEmpty) {
      if (_citiesFailed || !_loadingCities) _loadCities();
      return;
    }
    final picked = await Get.bottomSheet<CourierCity>(
      _CityPickerSheet(
        cities: _cities,
        selectedId: _city?.id,
        language: _lang,
        explain: explain,
      ),
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    );
    if (picked != null && mounted) _setCity(picked);
  }

  String get _cityName => _city?.nameFor(_lang) ?? '';

  // ---- Appel direct ------------------------------------------------------

  Future<void> _callToOrder() async {
    // Repeated taps: one call at a time, and the server also reuses the
    // customer's pending_call order from the last few minutes.
    final now = DateTime.now();
    if (_calling ||
        (_lastCallAt != null &&
            now.difference(_lastCallAt!) < const Duration(seconds: 4))) {
      return;
    }
    final city = _city;
    if (city == null) {
      _openCityPicker(explain: true);
      return;
    }
    if (!GuestGate.ensureLoggedIn()) return;
    final phone = city.dispatcherPhone;
    if (phone == null) {
      showAppToast(
        'cd_no_dispatcher'.trParams({'city': _cityName}),
        backgroundColor: _red,
      );
      return;
    }

    _lastCallAt = now;
    setState(() => _calling = true);
    final logging = _logCall(city.id, _vehicle);
    // Normally the order is logged before the dialer opens; never hold the
    // call back for long if the network is slow.
    await Future.any([
      logging,
      Future<bool>.delayed(const Duration(seconds: 4), () => false),
    ]);
    await _dial(phone);
    if (mounted) setState(() => _calling = false);
    logging.then((logged) {
      if (!logged) {
        showAppToast('cd_log_failed'.tr, backgroundColor: _red);
      }
    });
  }

  /// Logs the pending_call order, retrying in the background.
  Future<bool> _logCall(int cityId, String vehicle) async {
    const delays = [Duration(seconds: 3), Duration(seconds: 8)];
    for (var attempt = 0; attempt <= delays.length; attempt++) {
      try {
        await _courier.callOrder(
          cityId: cityId,
          vehicleType: vehicle,
          language: _lang,
        );
        return true;
      } on ApiException catch (error) {
        final code = error.statusCode ?? 0;
        // A refusal (validation, login) won't change on retry.
        if (code >= 400 && code < 500 && code != 408 && code != 429) {
          return false;
        }
      } catch (_) {}
      if (attempt < delays.length) await Future.delayed(delays[attempt]);
    }
    return false;
  }

  Future<void> _dial(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } catch (_) {}
    if (!opened) {
      showAppToast(
        'cd_dialer_failed'.trParams({'phone': phone}),
        backgroundColor: _red,
      );
    }
  }

  // ---- Sur la carte ------------------------------------------------------

  Future<void> _pickStop({required bool pickup}) async {
    final result = await Get.to<Map<String, dynamic>>(
      () => CourierSelectRecipientLocationScreen(
        title: pickup ? 'cd_select_pickup' : 'cd_select_dropoff',
      ),
    );
    if (!mounted || result == null) return;
    final title = result['title']?.toString() ?? '';
    final latitude = double.tryParse('${result['latitude']}');
    final longitude = double.tryParse('${result['longitude']}');
    if (title.isEmpty || latitude == null || longitude == null) return;
    final stop = _Stop(
      _address(title, result['subtitle']?.toString()),
      latitude,
      longitude,
    );
    // The city follows the pickup: a Nouakchott request went to the Atar
    // dispatcher, because Atar was the city used last.
    final found = pickup
        ? courierCityOf(_cities, _city, latitude, longitude)
        : null;
    if (found != null && found.id != _city?.id) {
      _setCity(found);
      showAppToast(
        'cd_city_changed'.trParams({'city': _cityName}),
        backgroundColor: const Color(0xFFFF5216),
      );
    } else if (!_insideCity(stop)) {
      showAppToast(
        'cd_outside_area'.trParams({'city': _cityName}),
        backgroundColor: _red,
      );
    }
    setState(() => pickup ? _pickup = stop : _dropoff = stop);
    _loadQuote();
    _fitMap();
  }

  String _address(String title, String? subtitle) {
    if (subtitle == null ||
        subtitle.isEmpty ||
        subtitle == title ||
        subtitle.startsWith('Lat:') ||
        subtitle.startsWith('Fetching') ||
        subtitle.startsWith('Please approve')) {
      return title;
    }
    return subtitle.length > title.length ? subtitle : title;
  }

  /// Same rule as the server: the city's polygon, else its radius, else no limit.
  bool _insideCity(_Stop stop) {
    final city = _city;
    return city == null ||
        (_insideArea(city, stop.latitude, stop.longitude) ?? true);
  }

  Future<void> _loadQuote() async {
    final city = _city;
    final pickup = _pickup;
    final dropoff = _dropoff;
    if (city == null || pickup == null || dropoff == null) {
      setState(() {
        _quote = null;
        _quoteError = null;
      });
      return;
    }
    final request = ++_quoteRequest;
    setState(() {
      _quoteLoading = true;
      _quoteError = null;
    });
    try {
      final quote = await _courier.cityQuote(
        cityId: city.id,
        pickup: pickup.toStop(),
        dropoff: dropoff.toStop(),
        language: _lang,
      );
      if (!mounted || request != _quoteRequest) return;
      setState(() => _quote = quote);
    } on ApiException catch (error) {
      if (!mounted || request != _quoteRequest) return;
      setState(() {
        _quote = null;
        _quoteError = error.message;
      });
      showAppToast(error.message, backgroundColor: _red);
    } finally {
      if (mounted && request == _quoteRequest) {
        setState(() => _quoteLoading = false);
      }
    }
  }

  double? _total(String vehicle) =>
      vehicle == 'car' ? _quote?.carTotal : _quote?.motoTotal;

  Future<void> _confirmPickup() async {
    if (_submitting) return;
    final city = _city;
    if (city == null) {
      _openCityPicker(explain: true);
      return;
    }
    final pickup = _pickup;
    final dropoff = _dropoff;
    if (pickup == null) {
      showAppToast('cd_pickup_first'.tr, backgroundColor: _red);
      return;
    }
    if (dropoff == null) {
      showAppToast('cd_dropoff_first'.tr, backgroundColor: _red);
      return;
    }
    if (!_insideCity(pickup) || !_insideCity(dropoff)) {
      showAppToast(
        'cd_outside_area'.trParams({'city': _cityName}),
        backgroundColor: _red,
      );
      return;
    }
    if (_quoteError != null) {
      showAppToast(_quoteError!, backgroundColor: _red);
      return;
    }
    final total = _total(_vehicle);
    if (total == null) {
      showAppToast(
        _quoteLoading ? 'cd_getting_price'.tr : 'cd_price_failed'.tr,
        backgroundColor: _red,
      );
      if (!_quoteLoading) _loadQuote();
      return;
    }
    if (!GuestGate.ensureLoggedIn()) return;

    setState(() => _submitting = true);
    try {
      final order = await _courier.mapOrder(
        cityId: city.id,
        vehicleType: _vehicle,
        pickup: pickup.toStop(),
        dropoff: dropoff.toStop(),
        language: _lang,
      );
      if (!mounted) return;
      final estimate = (order.total ?? total).round();
      Get.off(
        () => CourierBookingSuccessScreen(
          title: 'cd_booked_title'.tr,
          message: [
            if (order.orderCode != null)
              'cd_order_code'.trParams({'code': order.orderCode!}),
            '${'cd_estimate'.tr}: ${'mru'.trParams({'amount': '$estimate'})}',
            'cd_booked_body'.trParams({'city': _cityName}),
          ].join('\n'),
        ),
      );
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: _red);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ---- Map preview -------------------------------------------------------

  LatLng? get _cityCentre {
    final city = _city;
    if (city?.latitude == null || city?.longitude == null) return null;
    return LatLng(city!.latitude!, city.longitude!);
  }

  void _fitMap() {
    final map = _map;
    if (map == null) return;
    final points = [
      if (_pickup != null) LatLng(_pickup!.latitude, _pickup!.longitude),
      if (_dropoff != null) LatLng(_dropoff!.latitude, _dropoff!.longitude),
    ];
    if (points.length == 2) {
      final bounds = LatLngBounds(
        southwest: LatLng(
          math.min(points[0].latitude, points[1].latitude),
          math.min(points[0].longitude, points[1].longitude),
        ),
        northeast: LatLng(
          math.max(points[0].latitude, points[1].latitude),
          math.max(points[0].longitude, points[1].longitude),
        ),
      );
      map.animateCamera(CameraUpdate.newLatLngBounds(bounds, 48));
    } else if (points.length == 1) {
      map.animateCamera(CameraUpdate.newLatLngZoom(points.first, 14));
    } else if (_cityCentre != null) {
      map.animateCamera(CameraUpdate.newLatLngZoom(_cityCentre!, 12));
    }
  }

  // ---- UI ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.white,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _header(),
              const Divider(height: 1, thickness: 1, color: Color(0xFFEDEFF2)),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _segmented(),
                      const SizedBox(height: 18),
                      if (_tab == 0) ..._callTab() else ..._mapTab(),
                    ],
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFEDEFF2))),
                ),
                padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + bottomInset),
                child: _tab == 0
                    ? _primaryButton(
                        label: 'cd_call_to_order'.tr,
                        icon: Icons.phone_outlined,
                        busy: _calling,
                        onTap: _callToOrder,
                      )
                    : _primaryButton(
                        label: 'cd_confirm_pickup'.tr,
                        busy: _submitting,
                        onTap: _confirmPickup,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(8, 10, 16, 12),
      child: Row(
        children: [
          AppBackButton(onTap: () => Get.back()),
          const SizedBox(width: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'lib/assets/images/saimpex_logo.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox(width: 40),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'cd_brand'.tr,
                  style: AppFonts.outfit(
                    color: _ink,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                Text(
                  'cd_courier'.tr,
                  style: AppFonts.outfit(
                    color: _muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          _cityChip(),
        ],
      ),
    );
  }

  Widget _cityChip() {
    final label = _city != null
        ? _cityName
        : _loadingCities
        ? 'cd_detecting_city'.tr
        : 'cd_city'.tr;
    return GestureDetector(
      onTap: _loadingCities ? null : () => _openCityPicker(),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 170),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F3F6),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_loadingCities)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _orange,
                ),
              )
            else
              const Icon(Icons.location_on_outlined, color: _orange, size: 20),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.outfit(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmented() {
    Widget segment(int index, IconData icon, String label) {
      final selected = _tab == index;
      return Expanded(
        child: GestureDetector(
          onTap: () {
            setState(() => _tab = index);
            if (index == 1) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _fitMap());
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 46,
            decoration: BoxDecoration(
              color: selected ? _orange : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: _orange.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: selected ? Colors.white : _orange),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.outfit(
                      color: selected ? Colors.white : const Color(0xFF4B5563),
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F3F6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          segment(0, Icons.phone_outlined, 'cd_tab_call'.tr),
          const SizedBox(width: 4),
          segment(1, Icons.map_outlined, 'cd_tab_map'.tr),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(
    text,
    style: AppFonts.outfit(
      color: _ink,
      fontSize: 18,
      fontWeight: FontWeight.w600,
    ),
  );

  List<Widget> _callTab() {
    return [
      _sectionTitle('cd_choose_vehicle'.tr),
      const SizedBox(height: 12),
      _vehicleRow(showPrices: false),
      const SizedBox(height: 18),
      if (_citiesFailed) ...[_retryCities(), const SizedBox(height: 14)],
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _orangeSoft,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFFDCC6)),
        ),
        child: Row(
          children: [
            const Icon(Icons.headset_mic_outlined, color: _orange, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'cd_call_info'.tr,
                style: AppFonts.outfit(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      if (_city != null)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.verified_outlined, color: _ink, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'cd_city_country'.trParams({'city': _cityName}),
                      style: AppFonts.outfit(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'cd_call_service'.tr,
                style: AppFonts.outfit(
                  color: _muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
    ];
  }

  Widget _retryCities() {
    return GestureDetector(
      onTap: _loadCities,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.refresh_rounded, color: _red),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'cd_cities_failed'.tr,
                style: AppFonts.outfit(
                  color: _red,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _mapTab() {
    return [
      _addressCard(),
      const SizedBox(height: 16),
      _mapPreview(),
      const SizedBox(height: 20),
      _sectionTitle('cd_choose_vehicle'.tr),
      const SizedBox(height: 12),
      _vehicleRow(showPrices: true),
    ];
  }

  Widget _addressCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 12, 6),
      child: Column(
        children: [
          _addressRow(
            dot: _blue,
            label: 'cd_pickup'.tr,
            value: _pickup?.address,
            placeholder: 'cd_add_pickup'.tr,
            onTap: () => _pickStop(pickup: true),
            connectorBelow: true,
          ),
          const Divider(height: 1, indent: 26, color: Color(0xFFEDEFF2)),
          _addressRow(
            dot: _orange,
            label: 'cd_dropoff'.tr,
            value: _dropoff?.address,
            placeholder: 'cd_add_dropoff'.tr,
            onTap: () => _pickStop(pickup: false),
            connectorAbove: true,
          ),
        ],
      ),
    );
  }

  Widget _addressRow({
    required Color dot,
    required String label,
    required String? value,
    required String placeholder,
    required VoidCallback onTap,
    bool connectorAbove = false,
    bool connectorBelow = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 14,
              height: 44,
              child: CustomPaint(
                painter: _DotPainter(
                  color: dot,
                  above: connectorAbove,
                  below: connectorBelow,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppFonts.outfit(
                      color: _muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value ?? placeholder,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.outfit(
                      color: value == null ? _muted : _ink,
                      fontSize: 16,
                      fontWeight: value == null
                          ? FontWeight.w400
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF9CA3AF)),
          ],
        ),
      ),
    );
  }

  Widget _mapPreview() {
    final centre = _pickup != null
        ? LatLng(_pickup!.latitude, _pickup!.longitude)
        : _dropoff != null
        ? LatLng(_dropoff!.latitude, _dropoff!.longitude)
        : _cityCentre;
    if (centre == null) return const SizedBox.shrink();
    final markers = <Marker>{
      if (_pickup != null)
        Marker(
          markerId: const MarkerId('A'),
          position: LatLng(_pickup!.latitude, _pickup!.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
          infoWindow: const InfoWindow(title: 'A'),
        ),
      if (_dropoff != null)
        Marker(
          markerId: const MarkerId('B'),
          position: LatLng(_dropoff!.latitude, _dropoff!.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange,
          ),
          infoWindow: const InfoWindow(title: 'B'),
        ),
    };
    final lines = <Polyline>{
      if (_pickup != null && _dropoff != null)
        Polyline(
          polylineId: const PolylineId('route'),
          points: [
            LatLng(_pickup!.latitude, _pickup!.longitude),
            LatLng(_dropoff!.latitude, _dropoff!.longitude),
          ],
          color: _orange,
          width: 4,
          patterns: [PatternItem.dash(18), PatternItem.gap(10)],
        ),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 160,
        decoration: BoxDecoration(border: Border.all(color: _line)),
        child: GoogleMap(
          initialCameraPosition: CameraPosition(target: centre, zoom: 13),
          markers: markers,
          polylines: lines,
          zoomControlsEnabled: false,
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
          compassEnabled: false,
          scrollGesturesEnabled: false,
          zoomGesturesEnabled: false,
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
          onMapCreated: (controller) {
            _map = controller;
            WidgetsBinding.instance.addPostFrameCallback((_) => _fitMap());
          },
        ),
      ),
    );
  }

  Widget _vehicleRow({required bool showPrices}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _vehicleCard('moto', showPrices: showPrices)),
          const SizedBox(width: 14),
          Expanded(child: _vehicleCard('car', showPrices: showPrices)),
        ],
      ),
    );
  }

  Widget _vehicleCard(String vehicle, {required bool showPrices}) {
    final selected = _vehicle == vehicle;
    final isCar = vehicle == 'car';
    final total = _total(vehicle);
    final hasAddresses = _pickup != null && _dropoff != null;
    String priceText;
    if (!hasAddresses) {
      priceText = 'cd_price_after_addresses'.tr;
    } else if (_quoteLoading) {
      priceText = '…';
    } else if (total == null) {
      priceText = _quote != null ? 'cd_no_price'.tr : '—';
    } else {
      priceText = 'mru'.trParams({'amount': '${total.round()}'});
    }

    return GestureDetector(
      onTap: () => setState(() => _vehicle = vehicle),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            // Full width of its half: without it the Stack sizes the card to its text,
            // so Moto and Car came out with different widths.
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
            decoration: BoxDecoration(
              color: selected ? _orangeSoft : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? _orange : _line,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 76,
                  child: Image.asset(
                    isCar
                        ? 'lib/assets/images/minivan.png'
                        : 'lib/assets/images/bike.png',
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(
                      isCar ? Icons.local_shipping_outlined : Icons.two_wheeler,
                      size: 48,
                      color: _muted,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  (isCar ? 'cd_car' : 'cd_moto').tr,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                if (!showPrices)
                  Text(
                    (isCar ? 'cd_car_rate' : 'cd_moto_rate').tr,
                    textAlign: TextAlign.center,
                    style: AppFonts.outfit(
                      color: _muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                    ),
                  )
                else ...[
                  if (_quote != null)
                    Text(
                      'cd_km'.trParams({
                        'km': _quote!.distanceKm.toStringAsFixed(1),
                      }),
                      style: AppFonts.outfit(
                        color: _muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    priceText,
                    textAlign: TextAlign.center,
                    style: AppFonts.outfit(
                      color: total != null
                          ? (selected ? _orange : const Color(0xFF374151))
                          : _muted,
                      fontSize: total != null ? 18 : 13,
                      fontWeight: total != null
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (selected)
            PositionedDirectional(
              top: 10,
              end: 10,
              child: Container(
                width: 24,
                height: 24,
                decoration: const BoxDecoration(
                  color: _orange,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _primaryButton({
    required String label,
    required VoidCallback onTap,
    IconData? icon,
    bool busy = false,
  }) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        height: 56,
        width: double.infinity,
        decoration: BoxDecoration(
          color: busy ? _orange.withValues(alpha: 0.7) : _orange,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: _orange.withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 22),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    label,
                    style: AppFonts.outfit(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Stop {
  const _Stop(this.address, this.latitude, this.longitude);

  final String address;
  final double latitude;
  final double longitude;

  CourierStop toStop() =>
      CourierStop(address: address, latitude: latitude, longitude: longitude);
}

/// Whether the point is in the city's service area; null when it has none.
bool? _insideArea(CourierCity city, double lat, double lng) {
  if (city.serviceArea.length >= 3) {
    return _pointInPolygon(lat, lng, city.serviceArea);
  }
  final radius = city.serviceRadiusKm ?? 0;
  if (radius <= 0 || city.latitude == null || city.longitude == null) {
    return null;
  }
  return _distanceKm(city.latitude!, city.longitude!, lat, lng) <= radius;
}

/// The city a pickup belongs to: one whose service area contains it, else the
/// nearest when [current] has no area either. [current] when it can't be told
/// (same rule as the server, which refuses the wrong city).
CourierCity? courierCityOf(
  List<CourierCity> cities,
  CourierCity? current,
  double lat,
  double lng,
) {
  final inCurrent = current == null ? null : _insideArea(current, lat, lng);
  if (inCurrent == true) return current;
  CourierCity? inside;
  CourierCity? nearest;
  var best = double.infinity;
  for (final city in cities) {
    if (_insideArea(city, lat, lng) == true) inside ??= city;
    if (city.latitude == null || city.longitude == null) continue;
    final km = _distanceKm(city.latitude!, city.longitude!, lat, lng);
    if (km < best) {
      best = km;
      nearest = city;
    }
  }
  if (inside != null) return inside;
  if (current == null || inCurrent == false || current.latitude == null) {
    return current;
  }
  return nearest ?? current;
}

double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const earth = 6371.0;
  double rad(double degrees) => degrees * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLon / 2), 2);
  return earth * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

bool _pointInPolygon(double lat, double lng, List<(double, double)> polygon) {
  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final (latI, lngI) = polygon[i];
    final (latJ, lngJ) = polygon[j];
    final crosses = (latI > lat) != (latJ > lat);
    if (crosses) {
      final dLat = (latJ - latI) == 0 ? 1e-12 : (latJ - latI);
      if (lng < (lngJ - lngI) * (lat - latI) / dLat + lngI) inside = !inside;
    }
  }
  return inside;
}

/// Route dot with the dotted connector between pickup and drop-off.
class _DotPainter extends CustomPainter {
  _DotPainter({required this.color, this.above = false, this.below = false});

  final Color color;
  final bool above;
  final bool below;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final dash = Paint()
      ..color = const Color(0xFFC4C9D0)
      ..strokeWidth = 1.5;
    void dotted(double from, double to) {
      for (var y = from; y < to; y += 5) {
        canvas.drawLine(
          Offset(centre.dx, y),
          Offset(centre.dx, math.min(y + 2, to)),
          dash,
        );
      }
    }

    if (above) dotted(-14, centre.dy - 7);
    if (below) dotted(centre.dy + 7, size.height + 14);
    canvas.drawCircle(centre, 6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _DotPainter old) =>
      old.color != color || old.above != above || old.below != below;
}

class _CityPickerSheet extends StatelessWidget {
  const _CityPickerSheet({
    required this.cities,
    required this.selectedId,
    required this.language,
    required this.explain,
  });

  final List<CourierCity> cities;
  final int? selectedId;
  final String language;
  final bool explain;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.7;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5E7EB),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'cd_pick_city'.tr,
                style: AppFonts.outfit(
                  color: _ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (explain) ...[
                const SizedBox(height: 6),
                Text(
                  'cd_pick_city_hint'.tr,
                  style: AppFonts.outfit(
                    color: _muted,
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (cities.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text('cd_no_cities'.tr),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: cities.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, color: Color(0xFFEDEFF2)),
                    itemBuilder: (context, index) {
                      final city = cities[index];
                      final selected = city.id == selectedId;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: () => Get.back(result: city),
                        leading: Icon(
                          Icons.location_on_outlined,
                          color: selected ? _orange : _muted,
                        ),
                        title: Text(
                          city.nameFor(language),
                          style: AppFonts.outfit(
                            color: _ink,
                            fontSize: 16,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        trailing: selected
                            ? const Icon(Icons.check_circle, color: _orange)
                            : null,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
