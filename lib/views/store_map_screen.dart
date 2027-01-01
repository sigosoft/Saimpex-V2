import 'package:saimpex_v2/widgets/keyboard_aware_sheet.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../controllers/home_controller.dart';
import '../controllers/select_location_controller.dart';
import '../utils/app_fonts.dart';
import '../utils/map_style.dart';
import '../widgets/app_back_button.dart';
import 'widgets/store_map_icons.dart';

/// Real stores on Google Maps: red pins that group into numbered bubbles when
/// they sit close together, the selected store as a larger orange pin with its
/// name above it, filter chips, and a swipeable card per store underneath
/// (swiping the cards follows the pins and tapping a pin shows its card).
/// [stores] are the cards the calling screen already loaded (`title` or
/// `name`, `image`, `rating`, `dist` or `distance_km`, `latitude`,
/// `longitude`, and when known `subtitle`, `cuisines`, `rating_count`, `time`,
/// `deliveryFee`, `is_open` / `isTemporarilyClosed`); stores without
/// coordinates are left off, and a card only shows what the store has.
/// [onOpen] opens a store's own screen; [openLabelKey] is the translation key
/// of the card's button ("View menu" for restaurants).
class StoreMapScreen extends StatefulWidget {
  const StoreMapScreen({
    super.key,
    required this.stores,
    required this.onOpen,
    this.openLabelKey = 'core_store_map_view_store',
  });

  final List<Map<String, dynamic>> stores;
  final void Function(Map<String, dynamic> store) onOpen;
  final String openLabelKey;

  @override
  State<StoreMapScreen> createState() => _StoreMapScreenState();
}

class _FilterOption {
  const _FilterOption(this.label, this.selected, this.toggle);

  final String label;
  final bool selected;
  final VoidCallback toggle;
}

class _StoreMapScreenState extends State<StoreMapScreen> {
  static const Color _deep = Color(0xFFC2410C);
  static const double _cardHeight = 212;
  static const double _dotsHeight = 24;

  /// A store counts as "Top rated" from this rating up.
  static const double _topRatedFrom = 4;

  final PageController _pageController = PageController(viewportFraction: 0.9);
  final TextEditingController _searchController = TextEditingController();
  final StoreMapIcons _icons = StoreMapIcons();
  final Set<String> _requestedIcons = {};
  GoogleMapController? _mapController;
  int _selectedIndex = 0;
  String _query = '';
  double _zoom = 13;
  int _zoomBucket = 26;
  bool _myLocationEnabled = false;

  bool _openNow = false;
  bool _topRated = false;
  bool _freeDelivery = false;
  String? _cuisine;

  static LatLng? _pointOf(Map<String, dynamic> store) {
    final lat = double.tryParse('${store['latitude'] ?? ''}');
    final lng = double.tryParse('${store['longitude'] ?? ''}');
    if (lat == null || lng == null || (lat == 0 && lng == 0)) return null;
    return LatLng(lat, lng);
  }

  static String _titleOf(Map<String, dynamic> store) =>
      '${store['title'] ?? store['name'] ?? ''}'.trim();

  static double? _ratingOf(Map<String, dynamic> store) =>
      double.tryParse('${store['rating'] ?? ''}');

  /// Open (true), closed (false), or not known for this kind of store (null).
  static bool? _isOpen(Map<String, dynamic> store) {
    if (store['isTemporarilyClosed'] == true || store['isClosed'] == true) {
      return false;
    }
    if (store.containsKey('is_open')) return '${store['is_open']}' != '0';
    if (store.containsKey('isTemporarilyClosed') ||
        store.containsKey('isClosed')) {
      return true;
    }
    return null;
  }

  static bool _isFree(Map<String, dynamic> store) {
    final fee = '${store['deliveryFee'] ?? ''}'.trim();
    return fee.isNotEmpty && fee == 'core_free_delivery'.tr;
  }

  /// The backend's catch-all label for a restaurant with no cuisine; it says
  /// nothing, so it is not offered as a filter.
  static const Set<String> _genericCuisines = {
    'restaurant',
    'restaurants',
    'مطعم',
  };

  static List<String> _cuisinesOf(Map<String, dynamic> store) {
    final raw = store['cuisines'];
    if (raw is! List) return const [];
    return [
      for (final cuisine in raw)
        if ('$cuisine'.trim().isNotEmpty &&
            !_genericCuisines.contains('$cuisine'.trim().toLowerCase()))
          '$cuisine'.trim(),
    ];
  }

  late final List<Map<String, dynamic>> _mappable = [
    for (final store in widget.stores)
      if (_pointOf(store) != null) store,
  ];

  late final bool _hasOpenData = _mappable.any((s) => _isOpen(s) != null);
  late final bool _hasRatings = _mappable.any((s) => (_ratingOf(s) ?? 0) > 0);
  late final bool _hasFree = _mappable.any(_isFree);

  /// Every cuisine the stores have, the most common first.
  late final List<String> _cuisines = () {
    final counts = <String, int>{};
    for (final store in _mappable) {
      for (final cuisine in _cuisinesOf(store)) {
        counts[cuisine] = (counts[cuisine] ?? 0) + 1;
      }
    }
    final names = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : a.compareTo(b);
      });
    return names;
  }();

  List<Map<String, dynamic>> get _stores {
    final query = _query.trim().toLowerCase();
    return [
      for (final store in _mappable)
        if ((query.isEmpty || _titleOf(store).toLowerCase().contains(query)) &&
            (!_openNow || _isOpen(store) != false) &&
            (!_topRated || (_ratingOf(store) ?? 0) >= _topRatedFrom) &&
            (!_freeDelivery || _isFree(store)) &&
            (_cuisine == null || _cuisinesOf(store).contains(_cuisine)))
          store,
    ];
  }

  @override
  void initState() {
    super.initState();
    // "Open now" starts on (as designed) unless it would hide every store.
    _openNow = _hasOpenData && _mappable.any((s) => _isOpen(s) != false);
    _ensureIcon('red', _icons.redPin);
    _checkLocationPermission();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  /// Draws an icon once, then redraws the map with it.
  void _ensureIcon(String key, Future<BitmapDescriptor> Function() make) {
    if (!_requestedIcons.add(key)) return;
    make().then((_) {
      if (mounted) setState(() {});
    });
  }

  /// Shows the blue "you are here" dot when location is already allowed
  /// (nothing is asked until the person taps the My location button).
  Future<void> _checkLocationPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      final allowed =
          permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      if (allowed && mounted) setState(() => _myLocationEnabled = true);
    } catch (_) {}
  }

  Future<void> _goToMyLocation() async {
    final controller = _mapController;
    if (controller == null) return;
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      final allowed =
          permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
      if (enabled && allowed) {
        final position = await Geolocator.getCurrentPosition(
          timeLimit: const Duration(seconds: 8),
        );
        if (mounted) setState(() => _myLocationEnabled = true);
        await controller.animateCamera(
          CameraUpdate.newLatLngZoom(
            LatLng(position.latitude, position.longitude),
            15,
          ),
        );
        return;
      }
    } catch (_) {}
    // No location: show the delivery address instead.
    await controller.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(
          SelectLocationController.selectedLatitude,
          SelectLocationController.selectedLongitude,
        ),
        14,
      ),
    );
  }

  // ---- filters --------------------------------------------------------

  List<_FilterOption> _options({required bool all}) {
    return [
      if (_hasOpenData)
        _FilterOption(
          'core_store_map_open_now'.tr,
          _openNow,
          () => _applyFilter(() => _openNow = !_openNow),
        ),
      if (_hasRatings)
        _FilterOption(
          'core_store_map_top_rated'.tr,
          _topRated,
          () => _applyFilter(() => _topRated = !_topRated),
        ),
      if (_hasFree)
        _FilterOption(
          'core_free_delivery'.tr,
          _freeDelivery,
          () => _applyFilter(() => _freeDelivery = !_freeDelivery),
        ),
      for (final cuisine in all ? _cuisines : _cuisines.take(3))
        _FilterOption(
          cuisine,
          _cuisine == cuisine,
          () => _applyFilter(
            () => _cuisine = _cuisine == cuisine ? null : cuisine,
          ),
        ),
    ];
  }

  void _applyFilter(VoidCallback change) {
    setState(() {
      change();
      _selectedIndex = 0;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    _frameStores();
  }

  void _resetFilters() {
    _applyFilter(() {
      _openNow = false;
      _topRated = false;
      _freeDelivery = false;
      _cuisine = null;
    });
  }

  void _openFilterSheet() {
    FocusScope.of(context).unfocus();
    showKeyboardAwareSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'core_store_map_filters'.tr,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        _resetFilters();
                        setSheet(() {});
                      },
                      child: Text(
                        'core_store_map_reset'.tr,
                        style: AppFonts.outfit(
                          color: _deep,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 10,
                  children: [
                    for (final option in _options(all: true))
                      _chip(option, onChanged: () => setSheet(() {})),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- map ------------------------------------------------------------

  /// Groups the pins that sit close together on screen into numbered bubbles;
  /// the selected store always keeps its own pin.
  Set<Marker> _buildMarkers(List<Map<String, dynamic>> stores, int selected) {
    final cell = _zoom >= 16 ? 0.0 : 90 / math.pow(2, _zoom);
    final groups = <String, List<int>>{};
    for (var index = 0; index < stores.length; index++) {
      if (index == selected) continue;
      final point = _pointOf(stores[index])!;
      final key = cell == 0
          ? '$index'
          : '${(point.latitude / cell).floor()}_${(point.longitude / cell).floor()}';
      groups.putIfAbsent(key, () => []).add(index);
    }

    final markers = <Marker>{};
    for (final entry in groups.entries) {
      final members = entry.value;
      if (members.length == 1) {
        markers.add(_pinMarker(stores, members.first, false));
      } else {
        markers.add(_clusterMarker(stores, entry.key, members));
      }
    }
    if (selected >= 0) markers.add(_pinMarker(stores, selected, true));
    return markers;
  }

  Marker _pinMarker(
    List<Map<String, dynamic>> stores,
    int index,
    bool selected,
  ) {
    final store = stores[index];
    final title = _titleOf(store);
    BitmapDescriptor? icon;
    if (selected) {
      _ensureIcon('selected|$title', () => _icons.selectedPin(title));
      icon = _icons.selectedCached(title);
    } else {
      icon = _icons.redPinCached();
    }
    return Marker(
      markerId: MarkerId('store_${store['id']}_$index'),
      position: _pointOf(store)!,
      icon:
          icon ??
          BitmapDescriptor.defaultMarkerWithHue(
            selected ? BitmapDescriptor.hueOrange : BitmapDescriptor.hueRed,
          ),
      anchor: icon == null ? const Offset(0.5, 1) : StoreMapIcons.pinAnchor,
      // The name is already on the pin; no second balloon on tap.
      infoWindow: InfoWindow.noText,
      zIndexInt: selected ? 2 : 0,
      onTap: () => _selectStore(index),
    );
  }

  Marker _clusterMarker(
    List<Map<String, dynamic>> stores,
    String key,
    List<int> members,
  ) {
    final points = [for (final index in members) _pointOf(stores[index])!];
    var lat = 0.0, lng = 0.0;
    for (final point in points) {
      lat += point.latitude;
      lng += point.longitude;
    }
    final count = members.length;
    _ensureIcon('cluster|$count', () => _icons.cluster(count));
    final icon = _icons.clusterCached(count);
    return Marker(
      markerId: MarkerId('cluster_${key}_$count'),
      position: LatLng(lat / count, lng / count),
      icon: icon ?? BitmapDescriptor.defaultMarkerWithHue(0),
      anchor: icon == null ? const Offset(0.5, 1) : StoreMapIcons.clusterAnchor,
      infoWindow: InfoWindow.noText,
      zIndexInt: 1,
      onTap: () => _zoomInto(points),
    );
  }

  Future<void> _zoomInto(List<LatLng> points) async {
    final controller = _mapController;
    if (controller == null || points.isEmpty) return;
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final point in points.skip(1)) {
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }
    if (north - south < 0.0002 && east - west < 0.0002) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(points.first, math.max(_zoom + 2, 16)),
      );
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        90,
      ),
    );
  }

  void _onSearch(String value) {
    setState(() {
      _query = value;
      _selectedIndex = 0;
    });
    if (_pageController.hasClients) _pageController.jumpToPage(0);
    _frameStores();
  }

  void _selectStore(int index) {
    setState(() => _selectedIndex = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    }
    final stores = _stores;
    if (index < stores.length) {
      final point = _pointOf(stores[index]);
      if (point != null) {
        _mapController?.animateCamera(CameraUpdate.newLatLng(point));
      }
    }
  }

  void _onCardChanged(int index) {
    final stores = _stores;
    if (index >= stores.length) return;
    setState(() => _selectedIndex = index);
    final point = _pointOf(stores[index]);
    if (point != null) {
      _mapController?.animateCamera(CameraUpdate.newLatLng(point));
    }
  }

  /// Fits every shown store on screen.
  Future<void> _frameStores() async {
    final controller = _mapController;
    final points = [for (final store in _stores) _pointOf(store)!];
    if (controller == null || points.isEmpty) return;
    if (points.length == 1) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(points.first, 14),
      );
      return;
    }
    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final point in points.skip(1)) {
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;
      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south, west),
          northeast: LatLng(north, east),
        ),
        72,
      ),
    );
  }

  // ---- build ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final stores = _stores;
    final selected = stores.isEmpty
        ? -1
        : _selectedIndex.clamp(0, stores.length - 1);
    final cardAreaHeight = _cardHeight + _dotsHeight + 10;

    return Scaffold(
      backgroundColor: const Color(0xFFF3ECE4),
      body: Stack(
        children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: stores.isEmpty
                    ? LatLng(
                        SelectLocationController.selectedLatitude,
                        SelectLocationController.selectedLongitude,
                      )
                    : _pointOf(stores.first)!,
                zoom: 13,
              ),
              // The light Figma map, without shop / hospital / bus icons.
              style: lightMapStyle,
              markers: _buildMarkers(stores, selected),
              // Keeps the map's own controls and the Google logo clear of the
              // bar and the card.
              padding: EdgeInsets.only(
                top: topInset + 112,
                bottom: bottomInset + cardAreaHeight,
              ),
              myLocationEnabled: _myLocationEnabled,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: false,
              mapToolbarEnabled: false,
              onTap: (_) => FocusScope.of(context).unfocus(),
              onMapCreated: (controller) {
                _mapController = controller;
                _frameStores();
              },
              onCameraMove: (position) => _zoom = position.zoom,
              onCameraIdle: () {
                final bucket = (_zoom * 2).round();
                if (bucket != _zoomBucket) {
                  setState(() => _zoomBucket = bucket);
                }
              },
            ),
          ),
          Positioned(
            top: topInset + 8,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      AppBackButton(onTap: () => Get.back()),
                      const SizedBox(width: 10),
                      Expanded(child: _buildSearchBox()),
                      const SizedBox(width: 10),
                      _buildFilterButton(),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _buildChips(),
              ],
            ),
          ),
          PositionedDirectional(
            end: 16,
            bottom: bottomInset + cardAreaHeight + 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildListButton(),
                const SizedBox(height: 12),
                _buildLocateButton(),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset + 10,
            child: stores.isEmpty
                ? Center(child: _buildEmptyCard())
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: _cardHeight,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: stores.length,
                          onPageChanged: _onCardChanged,
                          itemBuilder: (context, index) =>
                              _buildStoreCard(stores[index]),
                        ),
                      ),
                      _buildDots(stores.length, selected),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  BoxDecoration get _floating => BoxDecoration(
    color: Colors.white,
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.10),
        blurRadius: 10,
        offset: const Offset(0, 3),
      ),
    ],
  );

  Widget _buildSearchBox() {
    return Container(
      height: 46,
      decoration: _floating.copyWith(borderRadius: BorderRadius.circular(23)),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: Color(0xFF7A6A60), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: _onSearch,
              style: AppFonts.outfit(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'core_store_map_search_hint'.tr,
                hintStyle: AppFonts.outfit(
                  color: const Color(0xFF8A7D75),
                  fontSize: 12.5,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButton() {
    return GestureDetector(
      onTap: _openFilterSheet,
      child: Container(
        width: 46,
        height: 46,
        decoration: _floating.copyWith(borderRadius: BorderRadius.circular(16)),
        child: const Icon(
          Icons.tune_rounded,
          color: Color(0xFF2C2520),
          size: 22,
        ),
      ),
    );
  }

  Widget _chip(_FilterOption option, {VoidCallback? onChanged}) {
    return GestureDetector(
      onTap: () {
        option.toggle();
        onChanged?.call();
      },
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: option.selected ? _deep : Colors.white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: option.selected ? _deep : const Color(0xFFE6DDD5),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (option.selected) ...[
              const Icon(Icons.check_rounded, color: Colors.white, size: 16),
              const SizedBox(width: 6),
            ],
            Text(
              option.label,
              style: AppFonts.outfit(
                color: option.selected ? Colors.white : const Color(0xFF2C2520),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChips() {
    final options = _options(all: false);
    if (options.isEmpty) return const SizedBox(height: 38);
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) => _chip(options[index]),
      ),
    );
  }

  Widget _buildListButton() {
    return GestureDetector(
      onTap: () => Get.back(),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: _floating.copyWith(borderRadius: BorderRadius.circular(22)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.format_list_bulleted_rounded,
              color: Color(0xFF2C2520),
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              'core_store_map_list'.tr,
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocateButton() {
    return GestureDetector(
      onTap: _goToMyLocation,
      child: Container(
        width: 46,
        height: 46,
        decoration: _floating.copyWith(shape: BoxShape.circle),
        child: const Icon(
          Icons.my_location_rounded,
          color: Color(0xFF2F6FED),
          size: 22,
        ),
      ),
    );
  }

  Widget _buildEmptyCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'core_store_map_empty'.tr,
        textAlign: TextAlign.center,
        style: AppFonts.outfit(
          color: const Color(0xFF7A6A60),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildDots(int count, int selected) {
    final shown = count.clamp(1, 5);
    final active = count <= 5 ? selected : (selected * shown / count).floor();
    return SizedBox(
      height: _dotsHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < shown; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: i == active ? 18 : 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i == active ? _deep : const Color(0xFFCFC6BD),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStoreCard(Map<String, dynamic> store) {
    final subtitle = '${store['subtitle'] ?? store['category'] ?? ''}'.trim();
    final rating = _ratingOf(store) ?? 0;
    final reviews = int.tryParse('${store['rating_count'] ?? ''}') ?? 0;
    final km = double.tryParse('${store['distance_km'] ?? ''}');
    final distance = '${store['dist'] ?? ''}'.trim().isNotEmpty
        ? '${store['dist']}'.trim()
        : km == null || km <= 0
        ? ''
        : 'st_km'.trParams({'km': km.toStringAsFixed(1)});
    final open = _isOpen(store);
    final time = '${store['time'] ?? ''}'.trim();
    final fee = '${store['deliveryFee'] ?? ''}'.trim();
    final id = '${store['id'] ?? ''}';
    final canLike =
        (int.tryParse('${store['restaurant_id'] ?? ''}') ?? 0) > 0 &&
        id.isNotEmpty &&
        Get.isRegistered<HomeController>();

    return GestureDetector(
      onTap: () => widget.onOpen(store),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFD9D2CB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      '${store['image'] ?? ''}',
                      width: 96,
                      height: 96,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        width: 96,
                        height: 96,
                        color: const Color(0xFFF3EFEA),
                        child: const Icon(Icons.store, color: Colors.grey),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _titleOf(store),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF2C2520),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (canLike) _buildHeart(id, store),
                          ],
                        ),
                        if (subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.outfit(
                              color: const Color(0xFF7A6A60),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            if (rating > 0) ...[
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFF2A413),
                                size: 15,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                rating.toStringAsFixed(1),
                                style: _metaStyle(bold: true),
                              ),
                              if (reviews > 0) ...[
                                const SizedBox(width: 4),
                                Text('($reviews)', style: _metaStyle()),
                              ],
                            ],
                            if (rating > 0 && distance.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                child: Text('·', style: _metaStyle()),
                              ),
                            if (distance.isNotEmpty)
                              Flexible(
                                child: Text(
                                  distance,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _metaStyle(),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (open != null) _buildStatusTag(open),
                            if (time.isNotEmpty)
                              _iconText(Icons.schedule_rounded, time),
                            if (fee.isNotEmpty)
                              _iconText(Icons.delivery_dining_rounded, fee),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Container(
              height: 46,
              width: double.infinity,
              decoration: BoxDecoration(
                color: _deep,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.openLabelKey.tr,
                    style: AppFonts.outfit(
                      color: Colors.white,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeart(String id, Map<String, dynamic> store) {
    final controller = Get.find<HomeController>();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.toggleLike(id, store),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: Obx(() {
          final liked = controller.likedItems.contains(id);
          return Icon(
            liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: liked ? const Color(0xFFE5483E) : const Color(0xFF2C2520),
            size: 22,
          );
        }),
      ),
    );
  }

  Widget _buildStatusTag(bool open) {
    final color = open ? const Color(0xFF1E8E4E) : const Color(0xFFD32F2F);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: open ? const Color(0xFFE5F6EB) : const Color(0xFFFDE8E6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        open ? 'core_open'.tr : 'core_category_closed'.tr,
        style: AppFonts.outfit(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _iconText(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF7A6A60)),
        const SizedBox(width: 4),
        Text(text, style: _metaStyle()),
      ],
    );
  }

  TextStyle _metaStyle({bool bold = false}) => AppFonts.outfit(
    color: const Color(0xFF4A453F),
    fontSize: 12,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
  );
}
