import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/order_tracking.dart';
import '../utils/toast_helper.dart';
import '../views/driver_chat_screen.dart';

/// The round Chat button beside [CallDriverButton] on the driver card: opens
/// the in-app chat with the order's driver (client ticket, 18 Dec). Writing
/// works while a driver is assigned and the order is not finished; the server
/// checks the same rule, and a finished chat stays readable.
class ChatDriverButton extends StatelessWidget {
  const ChatDriverButton({
    super.key,
    required this.order,
    this.fallbackOrderId,
    this.size = 44,
  });

  final OrderTracking order;

  /// Used when the response has no `order_id`.
  final int? fallbackOrderId;
  final double size;

  int get _orderId =>
      order.orderId > 0 ? order.orderId : (fallbackOrderId ?? 0);

  @override
  Widget build(BuildContext context) {
    final enabled = order.hasDriver && _orderId > 0;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'driver_chat_open'.tr,
      child: GestureDetector(
        onTap: () {
          if (!enabled) {
            showAppToast('driver_chat_not_available'.tr);
            return;
          }
          DriverChatScreen.open(_orderId, driverName: order.driverName);
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: enabled ? const Color(0xFF22C55E) : const Color(0xFFD9CFC9),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.chat_rounded, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
