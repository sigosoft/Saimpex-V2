import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../core/network/api_exception.dart';
import '../../models/courier_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/toast_helper.dart';
import '../../widgets/app_back_button.dart';
import '../terms_conditions_screen.dart';
import '../widgets/country_code_picker.dart';

import 'courier_review_booking_screen.dart';

import '../../utils/app_fonts.dart';
import '../terms_conditions_screen.dart';

class CourierDeliveryDetailsScreen extends StatefulWidget {
  final String pickupAddress;
  final String dropOffAddress;
  final String vehicleLabel;
  final String vehicleTime;
  final String vehiclePrice;
  final String vehicleImage;
  final int deliveryFee;
  final double pickupLatitude;
  final double pickupLongitude;
  final double dropOffLatitude;
  final double dropOffLongitude;
  final bool isExpress;

  const CourierDeliveryDetailsScreen({
    super.key,
    required this.pickupAddress,
    required this.dropOffAddress,
    required this.vehicleLabel,
    required this.vehicleTime,
    required this.vehiclePrice,
    required this.vehicleImage,
    required this.deliveryFee,
    required this.pickupLatitude,
    required this.pickupLongitude,
    required this.dropOffLatitude,
    required this.dropOffLongitude,
    required this.isExpress,
  });

  @override
  State<CourierDeliveryDetailsScreen> createState() =>
      _CourierDeliveryDetailsScreenState();
}

class _CourierDeliveryDetailsScreenState
    extends State<CourierDeliveryDetailsScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  /// Shown under the field after Confirm (BUG-103): every missing or wrong
  /// field at once, not only the first one in a 2-second toast.
  String? _nameError;
  String? _phoneError;
  final _descriptionController = TextEditingController();
  String countryCode = '+222';
  String countryFlag = '🇲🇷';

  /// Package size and what's inside (courier API `package_size`,
  /// `package_description`; there was no field for either, CA-39). A bigger
  /// size costs more, so it is re-quoted.
  String _packageSize = 'small';
  late int _deliveryFee = widget.deliveryFee;
  bool _quoting = false;

  static const _packageSizes = {
    'small': 'st_package_small',
    'medium': 'st_package_medium',
    'large': 'st_package_large',
  };

  Future<void> _selectSize(String size) async {
    if (size == _packageSize || _quoting) return;
    setState(() {
      _packageSize = size;
      _quoting = true;
    });
    try {
      final quote = await Get.find<CourierRepository>().quote(
        pickup: CourierStop(
          address: widget.pickupAddress,
          latitude: widget.pickupLatitude,
          longitude: widget.pickupLongitude,
        ),
        dropoff: CourierStop(
          address: widget.dropOffAddress,
          latitude: widget.dropOffLatitude,
          longitude: widget.dropOffLongitude,
        ),
        isExpress: widget.isExpress,
        packageSize: size,
        language: apiLanguageCode(),
      );
      if (mounted) setState(() => _deliveryFee = quote.deliveryFee.round());
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _quoting = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Widget _buildPackageCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'st_package'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                _quoting ? '…' : 'mru'.trParams({'amount': '$_deliveryFee'}),
                style: AppFonts.outfit(
                  color: const Color(0xFFFF5216),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final entry in _packageSizes.entries) ...[
                if (entry.key != 'small') const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _selectSize(entry.key),
                    child: Container(
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _packageSize == entry.key
                            ? const Color(0xFFFF5216)
                            : const Color(0xFFFAF6F0),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _packageSize == entry.key
                              ? const Color(0xFFFF5216)
                              : const Color(0xFFEAD8C9),
                        ),
                      ),
                      child: Text(
                        entry.value.tr,
                        style: AppFonts.outfit(
                          color: _packageSize == entry.key
                              ? Colors.white
                              : const Color(0xFF2C2520),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFAF6F0),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: TextField(
              controller: _descriptionController,
              maxLines: 2,
              maxLength: 300,
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 13,
              ),
              decoration: InputDecoration(
                hintText: 'st_package_description_hint'.tr,
                hintStyle: AppFonts.outfit(
                  color: const Color(0xFFA59A94),
                  fontSize: 12,
                ),
                border: InputBorder.none,
                isDense: true,
                counterText: '',
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String get _displayDropOff {
    final address = widget.dropOffAddress;
    if (address.contains(',')) {
      final parts = address.split(',');
      if (parts.length >= 2) {
        return '${parts[0].trim()}, ${parts[1].trim()}';
      }
    }
    return address;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFFDDCF),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFFFDDCF), Color(0xFFFFEEE5), Color(0xFFFAF6F0)],
            stops: [0.0, 0.28, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 8),
                        _buildRouteCard(),
                        const SizedBox(height: 14),
                        _buildRecipientCard(),
                        const SizedBox(height: 14),
                        _buildPackageCard(),
                        const SizedBox(height: 20),
                        _buildConfirmButton(),
                        const SizedBox(height: 24),
                        _buildGuidelinesDivider(),
                        const SizedBox(height: 20),
                        _buildSafetyGuidelinesCard(),
                        const SizedBox(height: 14),
                        _buildRestrictedItemsCard(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 44),
            child: Text(
              'st_delivery_details_guidelines'.tr,
              textAlign: TextAlign.center,
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRouteCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(18, 20, 14, 20),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  _routeDot(
                    fill: const Color(0xFF2F80ED),
                    halo: const Color(0xFFD6E6FB),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: CustomPaint(
                        painter: _VerticalDashedLinePainter(
                          color: const Color(0xFFD0C8C0),
                        ),
                      ),
                    ),
                  ),
                  _routeDot(
                    fill: const Color(0xFFFF5216),
                    halo: const Color(0xFFFFE0CC),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  _buildRouteRow(
                    label: 'st_pickup'.tr,
                    title: widget.pickupAddress,
                  ),
                  const SizedBox(height: 18),
                  _buildRouteRow(
                    label: 'st_drop_off'.tr,
                    title: _displayDropOff,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _routeDot({required Color fill, required Color halo}) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: halo, shape: BoxShape.circle),
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      ),
    );
  }

  Widget _buildRouteRow({required String label, required String title}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppFonts.outfit(
                  color: const Color(0xFFA59A94),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const Icon(
          Icons.chevron_right_rounded,
          color: Color(0xFFB8AFA8),
          size: 22,
        ),
      ],
    );
  }

  Widget _buildRecipientCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'st_recipient'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2C2520),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'st_recipient_name'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _nameError != null
                    ? const Color(0xFFEF4444)
                    : const Color(0xFFEAD8C9),
                width: _nameError != null ? 1.2 : 0.8,
              ),
            ),
            alignment: AlignmentDirectional.centerStart,
            child: TextField(
              controller: _nameController,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: 'st_recipient_name_hint'.tr,
                hintStyle: AppFonts.outfit(
                  color: const Color(0xFFA59A94),
                  fontSize: 12,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_nameError != null) _fieldError(_nameError!),
          const SizedBox(height: 16),
          Text(
            'st_phone_number'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _phoneError != null
                    ? const Color(0xFFEF4444)
                    : const Color(0xFFEAD8C9),
                width: _phoneError != null ? 1.2 : 0.8,
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => showCountryCodePicker(
                    onSelected: (code, flag) => setState(() {
                      countryCode = code;
                      countryFlag = flag;
                    }),
                  ),
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(countryFlag, style: const TextStyle(fontSize: 16)),
                      const SizedBox(width: 4),
                      Text(
                        countryCode,
                        textDirection: TextDirection.ltr,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Icon(
                        Icons.arrow_drop_down,
                        color: Color(0xFF7A6A60),
                        size: 18,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 22,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: const Color(0xFFEAD8C9),
                ),
                Expanded(
                  child: TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) {
                      if (_phoneError != null) {
                        setState(() => _phoneError = null);
                      }
                    },
                    // Digits only; "Test95200022" was accepted (CA-38).
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(15),
                    ],
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'st_phone_hint'.tr,
                      hintStyle: AppFonts.outfit(
                        color: const Color(0xFFA59A94),
                        fontSize: 12,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_phoneError != null) _fieldError(_phoneError!),
        ],
      ),
    );
  }

  Widget _fieldError(String text) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 4, top: 6),
    child: Text(
      text,
      style: AppFonts.outfit(
        color: const Color(0xFFEF4444),
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildConfirmButton() {
    return GestureDetector(
      onTap: () {
        if (_quoting) return;
        final name = _nameController.text.trim();
        final phone = _phoneController.text.trim();
        // Mauritanian numbers have 8 digits; others at least 6.
        final digits = phone.replaceAll(RegExp(r'\D'), '');
        final validLength = countryCode == '+222'
            ? digits.length == 8
            : digits.length >= 6;
        final nameError = name.isEmpty ? 'st_recipient_name_missing'.tr : null;
        final phoneError = phone.isEmpty
            ? 'st_recipient_phone_missing'.tr
            : (digits != phone || !validLength)
            ? 'st_recipient_phone_invalid'.tr
            : null;
        setState(() {
          _nameError = nameError;
          _phoneError = phoneError;
        });
        if (nameError != null || phoneError != null) {
          showAppToast(
            nameError != null && phoneError != null
                ? 'st_recipient_required'.tr
                : (nameError ?? phoneError)!,
            backgroundColor: const Color(0xFFEF4444),
          );
          return;
        }
        Get.to(
          () => CourierReviewBookingScreen(
            pickupAddress: widget.pickupAddress,
            dropOffAddress: widget.dropOffAddress,
            recipientName: name,
            recipientPhone: '$countryCode $phone',
            vehicleLabel: widget.vehicleLabel,
            vehicleTime: widget.vehicleTime,
            vehiclePrice: 'mru'.trParams({'amount': '$_deliveryFee'}),
            vehicleImage: widget.vehicleImage,
            deliveryFee: _deliveryFee,
            pickupLatitude: widget.pickupLatitude,
            pickupLongitude: widget.pickupLongitude,
            dropOffLatitude: widget.dropOffLatitude,
            dropOffLongitude: widget.dropOffLongitude,
            isExpress: widget.isExpress,
            packageSize: _packageSize,
            packageDescription: _descriptionController.text.trim(),
          ),
        );
      },
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
          ),
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5216).withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          'st_confirm_pickup'.tr,
          style: AppFonts.outfit(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildGuidelinesDivider() {
    return Row(
      children: [
        const Expanded(child: Divider(color: Color(0xFFEAD8C9), height: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'st_guidelines'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const Expanded(child: Divider(color: Color(0xFFEAD8C9), height: 1)),
      ],
    );
  }

  Widget _buildSafetyGuidelinesCard() {
    const items = [
      'st_guideline_sealed',
      'st_guideline_weight',
      'st_guideline_fragile',
    ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'st_safety_guidelines'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2F80ED),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(items.length, (index) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == items.length - 1 ? 0 : 8,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${index + 1}.',
                    style: AppFonts.outfit(
                      color: const Color(0xFF7A6A60),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      items[index].tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF7A6A60),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRestrictedItemsCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 0.8),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'st_restricted_items'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF8B2E2E),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'st_restricted_text'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          // M01: no separate courier policy exists yet, so the link opens the
          // Terms & Conditions page.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Get.to(
              () => const TermsConditionsScreen(isTermsAndConditions: true),
            ),
            child: Row(
              children: [
                Text(
                  'st_view_policy'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFFFF5216),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFFF5216),
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalDashedLinePainter extends CustomPainter {
  final Color color;

  _VerticalDashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    const dashHeight = 3.5;
    const gap = 3.0;
    var y = 0.0;
    final x = size.width / 2;

    while (y < size.height) {
      canvas.drawLine(Offset(x, y), Offset(x, y + dashHeight), paint);
      y += dashHeight + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalDashedLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
