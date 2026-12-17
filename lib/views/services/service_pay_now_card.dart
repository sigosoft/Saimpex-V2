import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../models/order_repository.dart';
import '../../models/service_booking_detail.dart';
import '../../utils/api_language.dart';
import '../../utils/app_fonts.dart';
import '../../utils/payment_page.dart';
import '../../utils/toast_helper.dart';

/// "Payment not completed" with a Pay now button on a service booking that
/// was booked online but not paid, e.g. after backing out of the payment page
/// (HS-08). Built in the booking screens' style; there is no Figma screen.
class ServicePayNowCard extends StatefulWidget {
  const ServicePayNowCard({
    super.key,
    required this.detail,
    required this.onPaid,
  });

  final ServiceBookingDetail detail;

  /// Reloads the booking once it is paid.
  final Future<void> Function() onPaid;

  /// The server still wants this booking paid online.
  static bool shows(ServiceBookingDetail? detail) =>
      detail != null &&
      detail.paymentRequired &&
      !detail.isPaid &&
      !detail.isCancelled &&
      detail.orderId != null;

  @override
  State<ServicePayNowCard> createState() => _ServicePayNowCardState();
}

class _ServicePayNowCardState extends State<ServicePayNowCard> {
  bool _busy = false;

  Future<void> _pay() async {
    final orderId = widget.detail.orderId;
    if (_busy || orderId == null) return;
    setState(() => _busy = true);
    try {
      // A fresh payment page for this booking, as the cart's second Pay does.
      final url = await Get.find<OrderRepository>().payOnline(
        orderId: orderId,
        language: apiLanguageCode(),
      );
      final page = paymentPageUrl(url);
      final paid = page == null ? false : await openPaymentPage(page);
      if (paid == true) {
        showAppToast(
          'svc_payment_received'.tr,
          backgroundColor: const Color(0xFF22C55E),
        );
        await widget.onPaid();
      } else {
        showAppToast(
          'svc_payment_not_completed'.tr,
          backgroundColor: const Color(0xFFEF4444),
        );
      }
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3EB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD8C2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFFF5216),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'svc_unpaid_title'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1A1A1A),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'svc_unpaid_body'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF5216), Color(0xFFFBAE08)],
                ),
              ),
              child: TextButton(
                onPressed: _busy ? null : _pay,
                style: TextButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'svc_pay_now'.tr,
                        style: AppFonts.outfit(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
