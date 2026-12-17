import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/app_back_button.dart';
import '../../core/network/api_exception.dart';
import '../../models/pharmacy_repository.dart';
import '../../utils/api_language.dart';

import '../../controllers/select_location_controller.dart';
import '../../utils/payment_methods.dart';
import '../widgets/coupons_sheet.dart';
import 'widgets/pharmacy_background.dart';
import '../../utils/wallet_balance.dart';

import '../../utils/app_fonts.dart';

/// What the customer chose on [PrescriptionCheckoutScreen]. [paymentType] is
/// wallet (3) or online (2); the server doesn't take cash for prescriptions.
typedef PrescriptionCheckoutChoice = ({
  bool delivery,
  String paymentType,
  String couponCode,
  String note,
});

/// Last step before paying a quotation. Pops with a [PrescriptionCheckoutChoice].
class PrescriptionCheckoutScreen extends StatefulWidget {
  final String pharmacyName;
  final num quoteAmount;

  /// With it the screen asks the server for the delivery fee, tax and total.
  final int? prescriptionId;

  const PrescriptionCheckoutScreen({
    super.key,
    required this.pharmacyName,
    required this.quoteAmount,
    this.prescriptionId,
  });

  @override
  State<PrescriptionCheckoutScreen> createState() =>
      _PrescriptionCheckoutScreenState();
}

class _PrescriptionCheckoutScreenState
    extends State<PrescriptionCheckoutScreen> {
  bool isDelivery = true;
  int selectedPaymentIndex = 0; // 0 wallet, 1 online
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _couponController = TextEditingController();

  // Only the methods Admin has switched on (utils/payment_methods.dart).
  bool get _walletEnabled => PaymentMethods.isOn(paymentTypeWallet);
  bool get _onlineEnabled => PaymentMethods.isOn(paymentTypeOnline);

  @override
  void initState() {
    super.initState();
    _applyPaymentMethods();
    PaymentMethods.refresh().then((changed) {
      if (changed && mounted) setState(_applyPaymentMethods);
    });
    _loadPreview();
  }

  // The server's price for this choice (delivery or pickup, coupon): the
  // delivery fee and tax were only worked out when paying (R3-BUG-014).
  Map<String, dynamic>? _preview;
  bool _previewLoading = false;
  int _previewRequest = 0;

  Future<void> _loadPreview() async {
    final id = widget.prescriptionId;
    if (id == null || id < 1 || !Get.isRegistered<PharmacyRepository>()) return;
    final request = ++_previewRequest;
    setState(() => _previewLoading = true);
    try {
      final location = SelectLocationController.selectedSubtitle.trim().isEmpty
          ? SelectLocationController.deliveryLabel.value
          : SelectLocationController.selectedSubtitle;
      final data = await Get.find<PharmacyRepository>().payPreview(
        prescriptionId: id,
        selfPickup: !isDelivery,
        latitude: SelectLocationController.selectedLatitude,
        longitude: SelectLocationController.selectedLongitude,
        location: location,
        language: apiLanguageCode(),
        couponCode: _couponController.text.trim(),
      );
      if (!mounted || request != _previewRequest) return;
      setState(() {
        _preview = data;
        _previewLoading = false;
      });
    } on ApiException {
      if (!mounted || request != _previewRequest) return;
      setState(() {
        _preview = null;
        _previewLoading = false;
      });
    }
  }

  num _previewNum(String key) => num.tryParse('${_preview?[key] ?? ''}') ?? 0;

  void _applyPaymentMethods() {
    if (!_walletEnabled) selectedPaymentIndex = 1;
    if (!_onlineEnabled) selectedPaymentIndex = 0;
  }

  @override
  void dispose() {
    _noteController.dispose();
    _couponController.dispose();
    super.dispose();
  }

  int get _itemTotal => widget.quoteAmount.round();

  /// The amount charged is the quote from the pharmacy.
  int get _toPay =>
      _preview == null ? _itemTotal : _previewNum('grand_total').round();

  String get _addressTitle => SelectLocationController.deliveryLabel.value;

  String get _addressSubtitle {
    final subtitle = SelectLocationController.selectedSubtitle.trim();
    return subtitle.isEmpty ? _addressTitle : subtitle;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PharmacyBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppBackButton(onTap: () => Navigator.pop(context)),
                  ),
                  Text(
                    'pw_checkout'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + bottomInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'pw_from_pharmacy'.trParams({'name': widget.pharmacyName}),
                style: AppFonts.outfit(
                  color: const Color(0xFFA59A94),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              if (isDelivery) ...[
                _buildDeliveryNote(),
                const SizedBox(height: 18),
              ],
              Text(
                'pw_delivery_type'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              _buildDeliveryTypeRow(),
              const SizedBox(height: 14),
              if (isDelivery)
                _buildAddressCard()
              else
                _buildPharmacyPickupCard(),
              const SizedBox(height: 18),
              _buildSaveMoreHeader(),
              const SizedBox(height: 10),
              _buildCouponField(),
              const SizedBox(height: 18),
              Text(
                'water_sub_payment'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (_walletEnabled) ...[
                const SizedBox(height: 10),
                _buildPaymentOption(
                  index: 0,
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'wallet_title'.tr,
                  subtitle: walletBalanceSubtitle(),
                ),
              ],
              if (_onlineEnabled) ...[
                const SizedBox(height: 10),
                _buildPaymentOption(
                  index: 1,
                  icon: Icons.credit_card_rounded,
                  title: 'water_sub_pay_online'.tr,
                  subtitle: 'pw_card_mobile_money'.tr,
                ),
              ],
              if (!_walletEnabled && !_onlineEnabled) ...[
                const SizedBox(height: 10),
                Text(
                  'pw_no_payment_method'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFFEF4444),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _buildSummaryCard(),
              const SizedBox(height: 20),
              _buildPayButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryNote() {
    return CustomPaint(
      painter: _DashedRRectPainter(color: const Color(0xFFD9D0C8), radius: 24),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: AlignmentDirectional.centerStart,
        child: TextField(
          controller: _noteController,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            hintText: 'pw_add_delivery_note'.tr,
            hintStyle: AppFonts.outfit(
              color: const Color(0xFFA59A94),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDeliveryTypeRow() {
    return Row(
      children: [
        Expanded(
          child: _deliveryTypeCard(
            selected: isDelivery,
            title: 'pw_delivery'.tr,
            // No fixed times: the server sends no delivery or pickup time.
            subtitle: '',
            onTap: () {
              setState(() => isDelivery = true);
              _loadPreview();
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _deliveryTypeCard(
            selected: !isDelivery,
            title: 'pw_self_pickup'.tr,
            subtitle: '',
            onTap: () {
              setState(() {
                isDelivery = false;
              });
              _loadPreview();
            },
          ),
        ),
      ],
    );
  }

  Widget _deliveryTypeCard({
    required bool selected,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF4EC) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? const Color(0xFFFF5216) : const Color(0xFFEAD8C9),
            width: selected ? 1.5 : 0.8,
          ),
        ),
        child: Row(
          children: [
            _radio(selected),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppFonts.outfit(
                      color: const Color(0xFFA59A94),
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _radio(bool selected) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? const Color(0xFFFF5216) : const Color(0xFFA59A94),
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.all(3),
      child: selected
          ? Container(
              decoration: const BoxDecoration(
                color: Color(0xFFFF5216),
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }

  Widget _buildAddressCard() {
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
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF0EA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.home_rounded,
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
                  _addressTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _addressSubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.outfit(
                    color: const Color(0xFFA59A94),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Text(
            'pw_edit'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPharmacyPickupCard() {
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
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Color(0xFFFFF0EA),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.local_pharmacy_rounded,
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
                  widget.pharmacyName,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.pharmacyName}, $_addressSubtitle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.outfit(
                    color: const Color(0xFFA59A94),
                    fontSize: 11,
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

  Widget _buildSaveMoreHeader() {
    return Row(
      children: [
        Text(
          'pw_save_more'.tr,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () async {
            final code = await showCouponsSheet(context);
            if (code == null || !mounted) return;
            setState(() => _couponController.text = code);
            _loadPreview();
          },
          child: Text(
            'pw_view_coupons'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCouponField() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.local_offer_outlined,
            color: Color(0xFFFF5216),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _couponController,
              onSubmitted: (_) => _loadPreview(),
              style: AppFonts.outfit(
                fontSize: 12,
                color: const Color(0xFF2C2520),
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'pw_enter_coupon'.tr,
                hintStyle: AppFonts.outfit(
                  color: const Color(0xFFA59A94),
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentOption({
    required int index,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = selectedPaymentIndex == index;
    return GestureDetector(
      onTap: () => setState(() => selectedPaymentIndex = index),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? const Color(0xFFFF5216) : const Color(0xFFEAD8C9),
            width: selected ? 1.5 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0EA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: const Color(0xFFFF5216), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppFonts.outfit(
                      color: const Color(0xFFA59A94),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            _radio(selected),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: const Color(0xFF1B2430),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'pw_quotation_summary_caps'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 14),
          _summaryRow(
            'pw_item_total'.tr,
            'mru'.trParams({'amount': '$_itemTotal'}),
          ),
          const SizedBox(height: 10),
          if (_preview == null)
            Text(
              _previewLoading ? '...' : 'pw_fees_worked_out_on_pay'.tr,
              style: AppFonts.outfit(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 11.5,
                height: 1.35,
              ),
            )
          else ...[
            if (isDelivery) ...[
              _summaryRow(
                'pw_delivery_fee'.tr,
                'mru'.trParams({
                  'amount': '${_previewNum('delivery_charge').round()}',
                }),
              ),
              const SizedBox(height: 10),
            ],
            if (_previewNum('tax') > 0) ...[
              _summaryRow(
                'svc_tax'.tr,
                'mru'.trParams({'amount': '${_previewNum('tax').round()}'}),
              ),
              const SizedBox(height: 10),
            ],
            if (_previewNum('coupon_discount') > 0)
              _summaryRow(
                'orders_coupon_discount'.tr,
                '- ${'mru'.trParams({'amount': '${_previewNum('coupon_discount').round()}'})}',
                valueColor: const Color(0xFF7DD87D),
              ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFF3A434E)),
          ),
          Row(
            children: [
              Text(
                'pw_to_pay'.tr,
                style: AppFonts.outfit(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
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

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Row(
      children: [
        Text(
          label,
          style: AppFonts.outfit(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: AppFonts.outfit(
            color: valueColor ?? Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildPayButton() {
    final canPay = _walletEnabled || _onlineEnabled;
    return GestureDetector(
      onTap: !canPay
          ? null
          : () => Navigator.pop<PrescriptionCheckoutChoice>(context, (
              delivery: isDelivery,
              paymentType: selectedPaymentIndex == 0
                  ? paymentTypeWallet
                  : paymentTypeOnline,
              couponCode: _couponController.text.trim(),
              // The note field only shows for delivery.
              note: isDelivery ? _noteController.text.trim() : '',
            )),
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: canPay
                ? const [Color(0xFFFF5216), Color(0xFFFFAE00)]
                : const [Color(0xFFD9D0C8), Color(0xFFD9D0C8)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5216).withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          'water_sub_pay'.trParams({'amount': '$_toPay'}),
          style: AppFonts.outfit(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  _DashedRRectPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.6, 0.6, size.width - 1.2, size.height - 1.2),
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.radius != radius;
  }
}
