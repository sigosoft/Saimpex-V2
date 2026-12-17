import 'package:get/get.dart';

/// Why an order was cancelled, from the remark of its "Cancelled" (status 10)
/// timeline entry. The server's fixed English remarks are shown in the app
/// language; a reason Admin typed is shown as written. Empty when the remark
/// says nothing more than "cancelled" (the customer's own cancel).
String cancelReasonLabel(String? remark) {
  final text = (remark ?? '').trim();
  final lower = text.toLowerCase();
  if (lower.isEmpty || lower == 'null' || lower == 'order cancelled') {
    return '';
  }
  // The reasons the customer picks in the cancel sheet are saved in English.
  if (lower == 'changed my mind') return 'core_cancel_reason_changed_mind'.tr;
  if (lower == 'found a better price') {
    return 'core_cancel_reason_better_price'.tr;
  }
  if (lower == 'wait time too long') {
    return 'core_cancel_reason_wait_too_long'.tr;
  }
  if (lower.contains('not accepted by vendor')) {
    return 'core_cancel_not_accepted'.tr;
  }
  // "Order Cancelled by Vendor", "... by pharmacy", "... by water vendor".
  if (RegExp(
    r'^order cancell?ed by (vendor|pharmacy|water vendor)$',
  ).hasMatch(lower)) {
    return 'core_cancel_by_store'.tr;
  }
  return text;
}
