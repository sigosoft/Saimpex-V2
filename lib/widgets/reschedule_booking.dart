import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/network/api_exception.dart';
import '../models/service_booking_detail.dart';
import '../models/service_repository.dart';
import '../utils/api_language.dart';
import '../utils/app_fonts.dart';
import '../utils/toast_helper.dart';
import '../views/services/car_wash_choose_slot_sheet.dart';
import '../views/services/service_booking_submit.dart';
import 'button_spinner.dart';

/// Moves a booking the provider has not accepted yet to another slot
/// (R2-BUG-014). Returns true when the server accepted the new slot.
/// [onSending] is called when a slot is picked and its request starts.
Future<bool> rescheduleBooking(
  BuildContext context,
  int? apiOrderId, {
  int? vendorId,
  VoidCallback? onSending,
}) async {
  if (apiOrderId == null || !Get.isRegistered<ServiceRepository>()) {
    showAppToast(
      'core_cancel_booking_unavailable'.tr,
      backgroundColor: const Color(0xFFEF4444),
    );
    return false;
  }
  // The times are the booking's own provider's, whatever was browsed last.
  var provider = vendorId;
  if (provider == null || provider < 1) {
    try {
      final detail = await loadServiceBooking(apiOrderId);
      provider = int.tryParse('${detail?['vendor_id'] ?? ''}');
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
      return false;
    }
    if (!context.mounted) return false;
  }
  final picked = await CarWashChooseSlotSheet.show(context, vendorId: provider);
  if (picked == null) return false;
  final day = picked['date'] as DateTime;
  final label = formatServiceSlotLabel(picked['slot'] as String);
  final window = serviceSlotWindow(day, label);
  if (window == null) return false;
  onSending?.call();
  try {
    final message = await Get.find<ServiceRepository>().rescheduleBooking(
      orderId: apiOrderId,
      start: window.$1,
      end: window.$2,
      slotLabel: label,
      language: apiLanguageCode(),
    );
    showAppToast(
      message.isEmpty ? 'svc_rescheduled'.tr : message,
      backgroundColor: const Color(0xFFFF5216),
    );
    return true;
  } on ApiException catch (error) {
    showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    return false;
  }
}

/// "Reschedule" button shown next to Cancel while a booking is pending.
class RescheduleBookingButton extends StatefulWidget {
  const RescheduleBookingButton({
    super.key,
    required this.apiOrderId,
    this.vendorId,
    required this.onDone,
  });

  final int? apiOrderId;

  /// The booking's provider; loaded from the booking when not given.
  final int? vendorId;

  /// Called after the server moved the booking (refresh the screen).
  final VoidCallback onDone;

  @override
  State<RescheduleBookingButton> createState() =>
      _RescheduleBookingButtonState();
}

class _RescheduleBookingButtonState extends State<RescheduleBookingButton> {
  bool _sending = false;

  Future<void> _reschedule() async {
    if (_sending) return;
    final bool moved;
    try {
      moved = await rescheduleBooking(
        context,
        widget.apiOrderId,
        vendorId: widget.vendorId,
        onSending: () {
          if (mounted) setState(() => _sending = true);
        },
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    // onDone may close the booking screen: not after the customer left it.
    if (moved && mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _reschedule,
      child: Container(
        width: double.infinity,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFE5102), Color(0xFFFFAE00)],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: _sending
            ? const ButtonSpinner()
            : Text(
                'svc_reschedule'.tr,
                style: AppFonts.outfit(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
