import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/api_exception.dart';
import '../../../models/order_repository.dart';
import '../../../models/pharmacy_repository.dart';
import '../../../utils/api_language.dart';
import '../../../utils/toast_helper.dart';

import '../../chat_screen.dart';
import '../../rating_reviews_screen.dart';
import '../../../widgets/cancel_order_bottom_sheet.dart';
import '../pharmacy_track_order_screen.dart';
import '../quotation_detail_screen.dart';
import '../pharmacy_paid_order_detail_screen.dart';
import '../pharmacy_item_order_detail_screen.dart';
import 'prescription_viewer.dart';

import '../../../utils/app_fonts.dart';

class PharmacyQuotationReadyCard extends StatefulWidget {
  final String pharmacyName;
  final String orderId;
  final String amount;
  final Duration expiresIn;

  /// False when the server sent no expiry: no countdown, and the quote
  /// stays payable. With an expiry, the card turns "expired" at zero.
  final bool hasExpiry;
  final int? prescriptionId;
  // Called after the quotation is declined, so the list can reload.
  final VoidCallback? onChanged;

  const PharmacyQuotationReadyCard({
    super.key,
    required this.pharmacyName,
    required this.orderId,
    required this.amount,
    required this.expiresIn,
    this.hasExpiry = true,
    this.prescriptionId,
    this.onChanged,
  });

  @override
  State<PharmacyQuotationReadyCard> createState() =>
      _PharmacyQuotationReadyCardState();
}

class _PharmacyQuotationReadyCardState
    extends State<PharmacyQuotationReadyCard> {
  late Duration _remaining;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remaining = widget.expiresIn;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining.inSeconds <= 0) {
        _timer?.cancel();
        return;
      }
      setState(() => _remaining -= const Duration(seconds: 1));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// The quote ran out: it showed 00:00:00 and still offered Review & Pay.
  bool get _expired => widget.hasExpiry && _remaining.inSeconds <= 0;

  String get _timerText {
    final h = _remaining.inHours.toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.pharmacyName,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _StatusBadge(
                      text: 'pw_quotation_ready_caps'.tr,
                      color: const Color(0xFF00A854),
                      bgColor: const Color(0xFFDDF7E8),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'pw_prescription_order'.trParams({'id': widget.orderId}),
                  style: AppFonts.outfit(
                    color: const Color(0xFFA59A94),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (widget.hasExpiry) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B2430),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: _expired
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFFF5216),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Icon(
                            _expired
                                ? Icons.timer_off_outlined
                                : Icons.alarm_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _expired
                                ? 'pw_quote_expired'.tr
                                : 'pw_quote_expires_in'.tr,
                            style: AppFonts.outfit(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!_expired)
                          Text(
                            _timerText,
                            textDirection: TextDirection.ltr,
                            style: AppFonts.outfit(
                              color: const Color(0xFFFF5216),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4EC),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'pw_quotation_summary'.tr,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'pw_item_total'.tr,
                            style: AppFonts.outfit(
                              color: const Color(0xFF8A7F77),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            widget.amount,
                            style: AppFonts.outfit(
                              color: const Color(0xFFFF5216),
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _SoftButton(
                        label: 'pw_decline_quotation'.tr,
                        outlined: true,
                        onTap: () async {
                          final id = widget.prescriptionId;
                          if (id == null) return;
                          final declined = await declineQuotation(context, id);
                          if (declined) widget.onChanged?.call();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          Get.to(
                            () => ChatScreen(
                              restaurant: {
                                'title': widget.pharmacyName,
                                'image': '',
                              },
                            ),
                          );
                        },
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5216),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline_rounded,
                                color: Colors.white,
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'pw_chat_with_pharmacy'.tr,
                                    style: AppFonts.outfit(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // An expired quote can't be paid: say what to do instead.
          if (_expired)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'pw_quote_expired_hint'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFF8A7F77),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
          else
            GestureDetector(
              onTap: () async {
                final declined = await Get.to<bool>(
                  () => QuotationDetailScreen(
                    orderId: widget.orderId,
                    pharmacyName: widget.pharmacyName,
                    expiresIn: _remaining,
                    prescriptionId: widget.prescriptionId,
                    amount: widget.amount,
                  ),
                );
                if (declined == true) widget.onChanged?.call();
              },
              child: Container(
                width: double.infinity,
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      'pw_review_and_pay'.tr,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      widget.amount,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Prescription requests being withdrawn and orders being rated from a card,
/// so a repeated tap sends nothing.
final _withdrawing = <int>{};
final _rating = <int>{};

class PharmacyActiveOrderCard extends StatelessWidget {
  final String pharmacyName;

  /// The server's English status (drives colours and pickup checks).
  final String statusText;

  /// The status shown on the badge, in the app's language.
  final String? statusLabel;
  final Color statusColor;
  final Color statusBgColor;
  final String detailsText;
  final String orderId;
  final int? apiOrderId;
  final bool showPrescription;

  /// The uploaded prescription, opened by "View Full Prescription".
  final String? prescriptionUrl;
  final bool showTrack;
  final bool canCancel;
  final bool delivered;

  /// Set on a prescription request card: Cancel withdraws the request.
  final int? prescriptionId;
  final int? vendorId;
  final VoidCallback? onChanged;

  const PharmacyActiveOrderCard({
    super.key,
    this.pharmacyName = '',
    required this.statusText,
    this.statusLabel,
    required this.statusColor,
    required this.statusBgColor,
    required this.detailsText,
    required this.orderId,
    this.vendorId,
    this.apiOrderId,
    this.showPrescription = false,
    this.prescriptionUrl,
    this.showTrack = true,
    this.canCancel = true,
    this.delivered = false,
    this.prescriptionId,
    this.onChanged,
  });

  void _cancel(BuildContext context) {
    final id = prescriptionId;
    if (showPrescription && apiOrderId == null && id != null) {
      _cancelRequest(id);
      return;
    }
    showCancelOrderBottomSheet(
      context,
      orderId: orderId,
      apiOrderId: apiOrderId,
      onCancelled: onChanged,
    );
  }

  /// Withdraws a prescription request that has no order yet (CA-30 API).
  Future<void> _cancelRequest(int id) async {
    if (!Get.isRegistered<PharmacyRepository>()) return;
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: Text('pw_cancel_request_title'.tr),
        content: Text('pw_cancel_request_body'.tr),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('core_cancel_no'.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text('pw_cancel_request_yes'.tr),
          ),
        ],
      ),
    );
    if (confirmed != true || !_withdrawing.add(id)) return;
    try {
      final message = await Get.find<PharmacyRepository>().cancelPrescription(
        prescriptionId: id,
        language: apiLanguageCode(),
      );
      showAppToast(
        message.isEmpty ? 'pw_cancel_request_done'.tr : message,
        backgroundColor: const Color(0xFFFF5216),
      );
      onChanged?.call();
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      _withdrawing.remove(id);
    }
  }

  void _openOrderDetails() {
    final id = apiOrderId;
    if (id != null && id > 0 && Get.isRegistered<OrderRepository>()) {
      final orders = Get.find<OrderRepository>();
      final language = apiLanguageCode();
      orders
          .orderDetails(orderId: id, language: language)
          .then((_) {
            return orders.rating(orderId: id, language: language);
          })
          .catchError((Object error) {
            if (error is ApiException) {
              showAppToast(
                error.message,
                backgroundColor: const Color(0xFFEF4444),
              );
            }
            return <String, dynamic>{};
          });
    }
    if (showPrescription) {
      Get.to(
        () => PharmacyPaidOrderDetailScreen(
          orderId: orderId,
          apiOrderId: apiOrderId,
          isDelivery: statusText != 'SELF PICKUP',
          pharmacyName: pharmacyName,
          prescriptionImageUrl: prescriptionUrl,
          vendorId: vendorId,
        ),
      );
    } else {
      Get.to(
        () => PharmacyItemOrderDetailScreen(
          orderId: orderId,
          apiOrderId: apiOrderId,
          isDelivery: statusText != 'SELF PICKUP',
          vendorId: vendorId,
          orderType: 3,
        ),
      );
    }
  }

  Future<void> _rateOrder(BuildContext context) async {
    final id = apiOrderId;
    if (id == null || id < 1 || !Get.isRegistered<OrderRepository>()) return;
    final orders = Get.find<OrderRepository>();
    final language = apiLanguageCode();
    if (!_rating.add(id)) return;
    try {
      await orders.rating(orderId: id, language: language);
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
      return;
    } finally {
      _rating.remove(id);
    }
    if (!context.mounted) return;
    var vendorRating = 5;
    var driverRating = 5;
    final vendorComment = TextEditingController();
    final driverComment = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Widget stars(int value, ValueChanged<int> onPick) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (index) {
                  final star = index + 1;
                  return IconButton(
                    onPressed: () => setDialogState(() => onPick(star)),
                    icon: Icon(
                      star <= value ? Icons.star : Icons.star_border,
                      color: const Color(0xFFFF5216),
                    ),
                  );
                }),
              );
            }

            return AlertDialog(
              title: Text('pw_rate_order'.tr, style: AppFonts.outfit()),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('pw_pharmacy'.tr, style: AppFonts.outfit()),
                  stars(vendorRating, (value) => vendorRating = value),
                  TextField(
                    controller: vendorComment,
                    decoration: InputDecoration(hintText: 'pw_comment'.tr),
                  ),
                  const SizedBox(height: 8),
                  Text('pw_driver'.tr, style: AppFonts.outfit()),
                  stars(driverRating, (value) => driverRating = value),
                  TextField(
                    controller: driverComment,
                    decoration: InputDecoration(hintText: 'pw_comment'.tr),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text('cancel'.tr),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text('pw_submit'.tr),
                ),
              ],
            );
          },
        );
      },
    );
    final vendorText = vendorComment.text.trim();
    final driverText = driverComment.text.trim();
    vendorComment.dispose();
    driverComment.dispose();
    if (submitted != true || !_rating.add(id)) return;
    try {
      final message = await orders.submitRating(
        orderId: id,
        vendorRating: vendorRating,
        driverRating: driverRating,
        vendorComment: vendorText,
        driverComment: driverText,
        language: language,
      );
      showAppToast(message, backgroundColor: const Color(0xFFFF5216));
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
      return;
    } finally {
      _rating.remove(id);
    }
    final vendor = vendorId;
    if (vendor == null || vendor < 1 || !context.mounted) return;
    Get.to(
      () => RatingReviewsScreen(
        target: ReviewTarget(
          type: 'provider',
          expectedSubjectType: 'pharmacy',
          title: pharmacyName,
          vendorId: vendor,
          vendorType: 4,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _openOrderDetails,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    pharmacyName,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                _StatusBadge(
                  text: statusLabel ?? statusText,
                  color: statusColor,
                  bgColor: statusBgColor,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              detailsText,
              style: AppFonts.outfit(
                color: const Color(0xFFA59A94),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (showPrescription) ...[
              const SizedBox(height: 12),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => openPrescription(context, prescriptionUrl),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F0EC),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: Container(
                          width: 42,
                          height: 42,
                          color: Colors.white,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.description_outlined,
                            color: Color(0xFFA59A94),
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              // The stored file name is random; name it instead.
                              'pw_prescription'.tr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.outfit(
                                color: const Color(0xFF2C2520),
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  'pw_view_full_prescription'.tr,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFFFF5216),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.open_in_new_rounded,
                                  color: Color(0xFFFF5216),
                                  size: 13,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (canCancel || showTrack) const SizedBox(height: 12),
            Row(
              children: [
                if (canCancel)
                  Expanded(
                    child: _SoftButton(
                      label: 'cancel'.tr,
                      onTap: () => _cancel(context),
                    ),
                  ),
                if (showTrack) ...[
                  if (canCancel) const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        Get.to(
                          () => PharmacyTrackOrderScreen(
                            orderId: orderId,
                            apiOrderId: apiOrderId,
                          ),
                        );
                      },
                      child: Container(
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFFFF5216,
                              ).withValues(alpha: 0.22),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'pw_track_order'.tr,
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (delivered || statusText.toUpperCase().contains('DELIVER')) ...[
              const SizedBox(height: 10),
              GestureDetector(
                onTap: () => _rateOrder(context),
                child: Container(
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: const Color(0xFFFF5216)),
                  ),
                  child: Text(
                    'pw_rate_order'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFFFF5216),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Center(
              child: GestureDetector(
                onTap: _openOrderDetails,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'pw_view_order_status_details'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFFFF5216),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFFFF5216),
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String text;
  final Color color;
  final Color bgColor;

  const _StatusBadge({
    required this.text,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: AppFonts.outfit(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _SoftButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool outlined;

  const _SoftButton({
    required this.label,
    required this.onTap,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color: outlined ? Colors.white : const Color(0xFFF3EFEA),
          borderRadius: BorderRadius.circular(30),
          border: outlined
              ? Border.all(color: const Color(0xFFE5DDD4), width: 1)
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
