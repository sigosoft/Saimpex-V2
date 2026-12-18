import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'car_wash_choose_slot_sheet.dart';
import 'car_wash_booking_success_screen.dart';
import 'service_booking_submit.dart';
import '../../widgets/app_back_button.dart';
import '../../core/network/api_exception.dart';
import '../../utils/wallet_balance.dart';
import '../../utils/payment_methods.dart';
import '../../utils/toast_helper.dart';
import '../../widgets/no_payment_method_note.dart';

import '../../utils/app_fonts.dart';

class CarWashCartScreen extends StatefulWidget {
  final String providerName;
  final String serviceTitle;
  final String serviceDescription;
  final String serviceImage;
  final String vehicleLabel;
  final String vehicleImage;
  final String plateNumber;
  final int servicePrice;
  final int basePrice;
  final int baseDurationMin;
  final DateTime slotDate;
  final String slotLabel;
  final List<Map<String, dynamic>> selectedAddons;
  final int selectedLocation;
  final String serviceAddress;
  final double? serviceLatitude;
  final double? serviceLongitude;
  final String homeInstructions;
  final int homeServiceFee;

  /// Every vehicle to book as `{name, plate, addons: [{name, quantity}]}`.
  /// Empty means just [vehicleLabel] with [selectedAddons].
  final List<Map<String, dynamic>> bookingVehicles;

  const CarWashCartScreen({
    super.key,
    this.bookingVehicles = const [],
    this.providerName = '',
    this.serviceTitle = '',
    this.serviceDescription = '',
    this.serviceImage = '',
    this.vehicleLabel = '',
    this.vehicleImage = '',
    this.plateNumber = '',
    this.servicePrice = 0,
    this.basePrice = 0,
    this.baseDurationMin = 0,
    required this.slotDate,
    required this.slotLabel,
    this.selectedAddons = const [],
    this.selectedLocation = 0,
    this.serviceAddress = '',
    this.serviceLatitude,
    this.serviceLongitude,
    this.homeInstructions = '',
    this.homeServiceFee = 0,
    Set<String>? initialAddonIds,
  });

  @override
  State<CarWashCartScreen> createState() => _CarWashCartScreenState();
}

class _CarWashCartScreenState extends State<CarWashCartScreen> {
  late DateTime _slotDate;
  late String _slotLabel;
  int _paymentIndex = 0; // mandatory — Wallet selected by default

  /// The option at each _paymentIndex: Wallet, Online, Cash (BUG-047: cash
  /// paid to the provider when the service is done).
  static const _paymentTypes = [
    paymentTypeWallet,
    paymentTypeOnline,
    paymentTypeCash,
  ];
  bool _noPaymentMethod = false;

  /// The server's price for this booking (customer/service/quote):
  /// `subtotal`, `tax`, `total`. Null while loading or when it failed.
  Map<String, dynamic>? _quote;
  String? _quoteError;

  /// Keeps the choice on a method Admin has switched on (wallet or online).
  void _applyPaymentMethods() {
    final type = PaymentMethods.keepOrFirstOn(
      _paymentTypes[_paymentIndex],
      _paymentTypes,
    );
    _noPaymentMethod = type == null;
    if (type != null) _paymentIndex = _paymentTypes.indexOf(type);
  }

  @override
  void initState() {
    super.initState();
    _applyPaymentMethods();
    // The balance may have changed since Home loaded (BUG-096).
    refreshWalletBalance().then((changed) {
      if (changed && mounted) setState(() {});
    });
    PaymentMethods.refresh().then((changed) {
      if (changed && mounted) setState(_applyPaymentMethods);
    });
    _slotDate = widget.slotDate;
    _slotLabel = widget.slotLabel;
    _loadQuote();
  }

  String get _paymentType => _paymentTypes[_paymentIndex];

  // Off-station the provider comes to this address.
  String? get _address => _atCustomer && widget.serviceAddress.trim().isNotEmpty
      ? widget.serviceAddress.trim()
      : null;

  List<Map<String, dynamic>> get _vehicles => widget.bookingVehicles.isNotEmpty
      ? widget.bookingVehicles
      : [
          {
            'name': widget.vehicleLabel,
            'plate': widget.plateNumber,
            'addons': [
              for (final addon in widget.selectedAddons)
                {'name': addon['title'], 'quantity': 1},
            ],
          },
        ];

  Future<void> _loadQuote() async {
    setState(() {
      _quote = null;
      _quoteError = null;
    });
    try {
      final quote = await quoteServiceBooking(
        slotDate: _slotDate,
        slotLabel: _slotLabel,
        paymentType: _paymentType,
        vehicles: _vehicles,
        place: _place,
        address: _address,
        latitude: _atCustomer ? widget.serviceLatitude : null,
        longitude: _atCustomer ? widget.serviceLongitude : null,
      );
      if (!mounted) return;
      setState(() {
        _quote = quote;
        if (quote == null) _quoteError = 'svc_choose_service_again'.tr;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _quoteError = error.message);
    } catch (_) {
      // Any other failure: say so instead of leaving the price on '...'.
      if (mounted) setState(() => _quoteError = 'ease_err_generic'.tr);
    }
  }

  num? _quoted(String key) => num.tryParse('${_quote?[key] ?? ''}');

  /// The provider's price before tax; the cart's own estimate until the
  /// server answers.
  int get _subtotal => (_quoted('subtotal') ?? widget.basePrice).round();
  int? get _tax => _quoted('tax')?.round();
  int get _toPay => (_quoted('total') ?? _subtotal).round();

  // Translation keys.
  static const _months = [
    'svc_month_1',
    'svc_month_2',
    'svc_month_3',
    'svc_month_4',
    'svc_month_5',
    'svc_month_6',
    'svc_month_7',
    'svc_month_8',
    'svc_month_9',
    'svc_month_10',
    'svc_month_11',
    'svc_month_12',
  ];

  String get _slotDisplay {
    final d = _slotDate;
    return '${d.day} ${_months[d.month - 1].tr} ${d.year}, $_slotLabel';
  }

  /// `place` for customer/service/book: station, home, workplace or other.
  static const _places = ['station', 'home', 'workplace', 'other'];

  String get _place => _places[widget.selectedLocation.clamp(0, 3)];

  bool get _atCustomer => _place != 'station';

  String get _locationText {
    if (_atCustomer) {
      final addr = widget.serviceAddress.trim();
      if (addr.isNotEmpty) return addr;
      return 'car_wash_at_home'.tr;
    }
    return 'car_wash_at_station_of'.trParams({'provider': widget.providerName});
  }

  Future<void> _changeSlot() async {
    final result = await CarWashChooseSlotSheet.show(context);
    if (result == null) return;
    setState(() {
      _slotDate = result['date'] as DateTime;
      _slotLabel = formatServiceSlotLabel(result['slot'] as String);
    });
    _loadQuote();
  }

  bool _booking = false;

  Future<void> _pay() async {
    if (_noPaymentMethod) {
      showAppToast(
        'payment_no_method'.tr,
        backgroundColor: const Color(0xFFEF4444),
      );
      return;
    }
    if (_booking) return;
    if (_quote == null) {
      // Pay tapped before the price arrived: say so instead of doing nothing.
      showAppToast(
        _quoteError ?? 'svc_getting_price'.tr,
        backgroundColor: const Color(0xFFEF4444),
      );
      return;
    }
    setState(() => _booking = true);
    final booking = await placeServiceBooking(
      shownTotal: _toPay,
      slotDate: _slotDate,
      slotLabel: _slotLabel,
      paymentType: _paymentType,
      place: _place,
      address: _address,
      latitude: _atCustomer ? widget.serviceLatitude : null,
      longitude: _atCustomer ? widget.serviceLongitude : null,
      vehicles: _vehicles,
      notes: widget.homeInstructions,
    );
    if (!mounted) return;
    setState(() => _booking = false);
    if (booking == null) return;
    Get.off(() => const CarWashBookingSuccessScreen());
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFDF9F5),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFDF9F5),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'svc_from_provider'.trParams({
                          'provider': widget.providerName,
                        }),
                        style: AppFonts.outfit(
                          color: const Color(0xFF9A8E86),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildOrderCard(),
                      const SizedBox(height: 22),
                      _sectionTitle('svc_washing_details'.tr),
                      const SizedBox(height: 12),
                      _buildLocationCard(),
                      const SizedBox(height: 10),
                      _buildSlotCard(),
                      const SizedBox(height: 22),
                      _sectionTitle('svc_payment'.tr),
                      const SizedBox(height: 12),
                      if (PaymentMethods.isOn(paymentTypeWallet)) ...[
                        _buildPaymentOption(
                          index: 0,
                          imageAsset: 'lib/assets/images/wallet.png',
                          title: 'wallet_title'.tr,
                          subtitle: walletBalanceSubtitle(),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (PaymentMethods.isOn(paymentTypeOnline))
                        _buildPaymentOption(
                          index: 1,
                          imageAsset: 'lib/assets/images/currency.png',
                          title: 'svc_online_payment'.tr,
                          subtitle: 'svc_card_mobile_money'.tr,
                        ),
                      if (PaymentMethods.isOn(paymentTypeCash)) ...[
                        const SizedBox(height: 10),
                        _buildPaymentOption(
                          index: 2,
                          imageAsset: 'lib/assets/images/Coin.png',
                          title: 'svc_pay_cash'.tr,
                          subtitle: 'svc_pay_cash_hint'.tr,
                        ),
                      ],
                      if (_noPaymentMethod) const NoPaymentMethodNote(),
                      const SizedBox(height: 22),
                      _buildPaymentDetailsCard(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(bottomInset),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppBackButton(onTap: () => Get.back()),
          ),
          Text(
            'svc_cart'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF1A1A1A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: AppFonts.outfit(
        color: const Color(0xFF1A1A1A),
        fontSize: 15.5,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _buildOrderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: const Color(0xFFF0F0F0),
                        child: Image.asset(
                          widget.vehicleImage,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Center(
                            child: Icon(
                              Icons.directions_car_rounded,
                              color: Color(0xFFFF5216),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 6,
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            widget.vehicleLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.outfit(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.plateNumber,
                      style: AppFonts.outfit(
                        color: const Color(0xFF1A1A1A),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.serviceTitle,
                      style: AppFonts.outfit(
                        color: const Color(0xFF6B6560),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  GestureDetector(
                    onTap: () => Get.back(),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.red,
                      size: 22,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => Get.back(),
                    child: Text(
                      'svc_edit'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFFFF5216),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildNestedServiceRow(
            image: widget.serviceImage,
            title: widget.serviceTitle,
            description: widget.serviceDescription,
            priceLabel: 'mru'.trParams({'amount': '${widget.servicePrice}'}),
          ),
          if (widget.selectedAddons.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'svc_addon_services'.tr,
              style: AppFonts.outfit(
                color: const Color(0xFF5C6578),
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < widget.selectedAddons.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _buildNestedServiceRow(
                image:
                    widget.selectedAddons[i]['image'] as String? ??
                    widget.serviceImage,
                title:
                    widget.selectedAddons[i]['title'] as String? ??
                    'svc_addon'.tr,
                description:
                    widget.selectedAddons[i]['description'] as String? ?? '',
                priceLabel: 'svc_plus_mru'.trParams({
                  'amount': '${widget.selectedAddons[i]['price'] ?? 0}',
                }),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildNestedServiceRow({
    required String image,
    required String title,
    required String description,
    required String priceLabel,
  }) {
    final isNetwork = image.startsWith('http');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F4F1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: isNetwork
                ? Image.network(
                    image,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _imageFallback(),
                  )
                : Image.asset(
                    image,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _imageFallback(),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1A1A1A),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.outfit(
                      color: const Color(0xFF8A7E76),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            priceLabel,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _imageFallback() {
    return Container(
      width: 52,
      height: 52,
      color: const Color(0xFFFFF3EB),
      child: const Icon(
        Icons.local_car_wash_rounded,
        color: Color(0xFFFF5216),
        size: 22,
      ),
    );
  }

  Widget _buildLocationCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: Color(0xFFFFF0E6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _atCustomer ? Icons.home_rounded : Icons.storefront_rounded,
              color: const Color(0xFFFF5216),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'svc_location'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1A1A1A),
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _locationText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.outfit(
                    color: const Color(0xFF8A7E76),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: Color(0xFFFF5216),
            size: 22,
          ),
        ],
      ),
    );
  }

  Widget _buildSlotCard() {
    return GestureDetector(
      onTap: _changeSlot,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3EB),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFFF5216), width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFFF5216).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: Color(0xFFFF5216),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'svc_your_slot'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFFFF5216),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _slotDisplay,
                    style: AppFonts.outfit(
                      color: const Color(0xFF1A1A1A),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFFFF5216),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentOption({
    required int index,
    required String imageAsset,
    required String title,
    required String subtitle,
  }) {
    final selected = _paymentIndex == index;
    return GestureDetector(
      onTap: () => setState(() {
        // Payment type is mandatory — switch between options, never clear.
        _paymentIndex = index;
      }),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0xFFFF5216) : Colors.transparent,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Image.asset(
              imageAsset,
              width: 36,
              height: 36,
              errorBuilder: (_, _, _) => const Icon(
                Icons.account_balance_wallet_rounded,
                color: Color(0xFFFF5216),
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppFonts.outfit(
                      color: const Color(0xFF1A1A1A),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppFonts.outfit(
                      color: const Color(0xFF8A7E76),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0xFFFF5216)
                      : const Color(0xFFC4B8AF),
                  width: 1.8,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF5216),
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentDetailsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2C),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'svc_payment_details'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),
          _paymentRow('svc_total'.tr, 'mru'.trParams({'amount': '$_subtotal'})),
          const SizedBox(height: 10),
          // "…" until the server has priced the booking.
          _paymentRow(
            'svc_tax'.tr,
            _tax == null ? '…' : 'mru'.trParams({'amount': '$_tax'}),
          ),
          if (_quoteError != null) ...[
            const SizedBox(height: 10),
            Text(
              _quoteError!,
              style: AppFonts.outfit(
                color: const Color(0xFFFF8A80),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: Color(0xFF4A4A4A)),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'svc_to_pay'.tr,
                style: AppFonts.outfit(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'mru'.trParams({'amount': '$_toPay'}),
                style: AppFonts.outfit(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _paymentRow(String label, String value, {Color? valueColor}) {
    return Row(
      children: [
        Text(
          label,
          style: AppFonts.outfit(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: AppFonts.outfit(
            color: valueColor ?? Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(double bottomInset) {
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 14 + bottomInset),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'svc_total_upper'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2E3A59),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'mru'.trParams({'amount': '$_toPay'}),
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: _pay,
            child: Container(
              width: double.infinity,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF5216).withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Text(
                _booking
                    ? 'svc_booking_in_progress'.tr
                    : 'svc_pay_amount'.trParams({'amount': '$_toPay'}),
                style: AppFonts.outfit(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
