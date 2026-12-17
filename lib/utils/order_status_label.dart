import 'package:get/get.dart';

/// Order list status in the app's language from the backend's status codes
/// 1–10 (as courier orders already do); any other value keeps [fallback], the
/// API's own text. A finished self-pickup order says "Picked up", not
/// "Delivered" (C-B26).
String orderStatusLabel(
  Object? status,
  String fallback, {
  bool selfPickup = false,
}) {
  final code = int.tryParse('${status ?? ''}');
  if (code == 9 && selfPickup) return 'core_status_9_pickup'.tr;
  return code != null && code >= 1 && code <= 10
      ? 'core_status_$code'.tr
      : fallback;
}

/// True only for a delivered order (status 9). The numeric status decides; the
/// text is a fallback and must not match "Out for delivery" / "On the way".
bool isOrderDelivered(Object? status, String statusText) {
  final code = int.tryParse('${status ?? ''}');
  if (code != null) return code == 9;
  return statusText.toLowerCase().contains('delivered');
}

/// The customer can cancel only before the store starts on the order:
/// status 1 (placed) or 2 (accepted). The server refuses from 3 on (BUG-027),
/// so the Cancel button is hidden from then. Unknown status: allowed.
bool isOrderCancellable(Object? status) {
  final code = int.tryParse('${status ?? ''}');
  return code == null || code <= 2;
}

/// True for a cancelled order (status 10), by number first, then by text.
bool isOrderCancelled(Object? status, String statusText) {
  final code = int.tryParse('${status ?? ''}');
  if (code != null) return code == 10;
  return statusText.toLowerCase().contains('cancel');
}
