import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../models/service_booking_detail.dart';
import '../../utils/app_fonts.dart';

/// Who cancelled a service booking and why (HS-21): "Rejected by the
/// provider", "Cancelled by SAIMPEX", ... with the reason. Built in the
/// booking screens' style; there is no Figma screen.
class ServiceCancelledCard extends StatelessWidget {
  const ServiceCancelledCard({super.key, required this.detail});

  final ServiceBookingDetail detail;

  static bool shows(ServiceBookingDetail? detail) =>
      detail != null && detail.isCancelled;

  String get _title => switch (detail.cancelledBy) {
    'provider' => 'svc_cancelled_by_provider'.tr,
    'customer' => 'svc_cancelled_by_you'.tr,
    'admin' => 'svc_cancelled_by_saimpex'.tr,
    'system' => 'svc_cancelled_auto'.tr,
    _ => 'core_status_10'.tr,
  };

  @override
  Widget build(BuildContext context) {
    final reason = detail.cancelReason;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE8E8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF5C2C2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.cancel_outlined, color: Color(0xFFC62828), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _title,
                  style: AppFonts.outfit(
                    color: const Color(0xFFC62828),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'svc_cancel_reason'.trParams({'reason': reason}),
                    style: AppFonts.outfit(
                      color: const Color(0xFF5A5048),
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
