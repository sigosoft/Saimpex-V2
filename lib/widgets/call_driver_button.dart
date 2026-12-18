import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/calls/call_manager.dart';
import '../models/order_tracking.dart';
import '../utils/toast_helper.dart';

/// The round Call button on the driver card: starts an in-app voice call
/// with the order's driver (no phone number involved). Calls work while a
/// driver is assigned and the order is not delivered or cancelled; the server
/// checks the same rule and answers with a message otherwise.
class CallDriverButton extends StatelessWidget {
  const CallDriverButton({
    super.key,
    required this.order,
    this.fallbackOrderId,
    this.size = 44,
    this.icon = Icons.call,
  });

  final OrderTracking order;

  /// Used when the response has no `order_id`.
  final int? fallbackOrderId;
  final double size;
  final IconData icon;

  int get _orderId =>
      order.orderId > 0 ? order.orderId : (fallbackOrderId ?? 0);

  bool get _enabled => order.hasDriver && !order.isFinished && _orderId > 0;

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'call_your_driver'.tr,
      child: GestureDetector(
        onTap: () {
          if (!enabled) {
            showAppToast('call_not_available'.tr);
            return;
          }
          CallManager.to.startOutgoing(
            orderId: _orderId,
            name: order.driverName,
            image: order.driverImage,
          );
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: enabled ? const Color(0xFFFF5216) : const Color(0xFFD9CFC9),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}
