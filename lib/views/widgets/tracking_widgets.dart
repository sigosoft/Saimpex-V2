import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../models/order_tracking.dart';

import '../../utils/app_fonts.dart';
import '../../widgets/call_driver_button.dart';
import '../../widgets/chat_driver_button.dart';

/// The info panel under the tracking map: status, order tag, the four-step
/// progress and the driver card, all from customer/trackOrder.
class TrackingSummary extends StatelessWidget {
  const TrackingSummary({
    super.key,
    required this.tracking,
    this.error,
    this.fallbackOrderCode = '',
    this.preparingLabel = 'core_tracking_preparing',
    this.selfPickup = false,
  });

  /// The order is self-pickup, as told by the screen that opened tracking
  /// (the trackOrder response has no is_self_pickup field).
  final bool selfPickup;

  final OrderTracking? tracking;
  final String? error;
  final String fallbackOrderCode;

  /// Second step's label, e.g. "Picking Items" for groceries. Translated
  /// when shown, so a translation key works here too.
  final String preparingLabel;

  @override
  Widget build(BuildContext context) {
    final data = tracking;
    if (data == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: error != null
              ? Text(
                  error!,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: const Color(0xFFA59A94),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                )
              : const CircularProgressIndicator(color: Color(0xFFFF5216)),
        ),
      );
    }

    final code = data.orderCode.isNotEmpty ? data.orderCode : fallbackOrderCode;
    final tag = [
      if (code.isNotEmpty)
        'core_tracking_order'.trParams({
          'code': code.startsWith('#') ? code : '#$code',
        }),
      if (data.vendorName.isNotEmpty) data.vendorName,
    ].join(' • ');
    final badgeColor = data.isCancelled
        ? const Color(0xFFE03A3A)
        : data.isDelivered
        ? const Color(0xFF00B25C)
        : const Color(0xFFFF5216);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            data.statusText.toUpperCase(),
            style: AppFonts.outfit(
              color: Colors.white,
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          data.statusText,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        // Batch trip: the driver delivers another order first.
        if (data.batchMessage.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.info_outline_rounded,
                  color: Color(0xFFFF5216),
                  size: 15,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.batchMessage,
                  style: AppFonts.outfit(
                    color: const Color(0xFF7A6A60),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (tag.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            tag,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (!data.isCancelled) _progress(data),
        // The driver asks for this code at the door (their app says it is
        // "under Track Order"); not needed once the order is finished. Orders
        // placed while Admin had the PIN off have none: no card at all.
        if (data.showsDeliveryPin && !data.isFinished) ...[
          const SizedBox(height: 16),
          pinCard(data.deliveryPin, orderCode: code),
        ],
        const SizedBox(height: 20),
        // A self-pickup order has no driver: show where to collect it.
        if (_pickup(data)) ...[
          if (!data.isCancelled) _pickupCard(data),
        ] else ...[
          Text(
            'core_tracking_your_driver'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2C2520),
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          driverCard(context, data),
        ],
      ],
    );
  }

  bool _pickup(OrderTracking data) => selfPickup || data.isSelfPickup;

  Widget _progress(OrderTracking data) {
    final pickup = _pickup(data);
    // A delivery order has a "Driver arrived" step before "Delivered"; pickup
    // and courier orders keep their four steps.
    final arrivedStep = !pickup && !data.isCourier;
    final steps = arrivedStep ? 5 : 4;
    final stage = pickup
        ? data.pickupStage
        : (arrivedStep ? data.deliveryStage : data.stage);
    Widget line(bool done) => Expanded(
      child: Container(
        height: 2,
        color: done ? const Color(0xFFFF5216) : const Color(0xFFEAD8C9),
      ),
    );
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Positioned(
          top: 18,
          left: 0,
          right: 0,
          // Equal columns: the line runs from the centre of the first node to
          // the centre of the last.
          child: Row(
            children: [
              const Spacer(),
              Expanded(
                flex: (steps - 1) * 2,
                child: Row(
                  children: [for (var i = 1; i < steps; i++) line(stage >= i)],
                ),
              ),
              const Spacer(),
            ],
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _node(
                stage >= 0,
                Icons.check,
                'core_tracking_placed'.tr,
                data.placedAt,
              ),
            ),
            Expanded(
              child: _node(
                stage >= 1,
                Icons.shopping_bag_outlined,
                preparingLabel.tr,
                data.timeOf(3).isNotEmpty ? data.timeOf(3) : data.timeOf(2),
              ),
            ),
            if (pickup) ...[
              Expanded(
                child: _node(
                  stage >= 2,
                  Icons.storefront_outlined,
                  'core_tracking_ready_pickup'.tr,
                  data.timeOf(4),
                ),
              ),
              Expanded(
                child: _node(
                  stage >= 3,
                  Icons.check,
                  'core_tracking_picked_up'.tr,
                  data.timeOf(9).isNotEmpty ? data.timeOf(9) : data.timeOf(7),
                ),
              ),
            ] else ...[
              Expanded(
                child: _node(
                  stage >= 2,
                  Icons.delivery_dining_rounded,
                  'core_tracking_on_the_way'.tr,
                  // When the driver started the delivery (8); picked up (7) until then.
                  data.timeOf(8).isNotEmpty ? data.timeOf(8) : data.timeOf(7),
                ),
              ),
              if (arrivedStep)
                Expanded(
                  child: _node(
                    stage >= 3,
                    Icons.location_on_outlined,
                    'core_tracking_arrived'.tr,
                    data.driverArrivedTime,
                  ),
                ),
              Expanded(
                child: _node(
                  stage >= steps - 1,
                  Icons.check,
                  'core_tracking_delivered'.tr,
                  data.timeOf(9),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// Self-pickup: the store to collect from and a message for the step the
  /// order is at (no map route, no driver).
  Widget _pickupCard(OrderTracking data) {
    final ready = data.pickupStage >= 2;
    final message = data.isFinished
        ? ''
        : (ready
              ? 'core_tracking_pickup_ready_msg'.tr
              : 'core_tracking_pickup_wait_msg'.tr);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.storefront_outlined,
            color: Color(0xFFFF5216),
            size: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'core_tracking_pickup_from'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF7A6A60),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                if (data.vendorName.isNotEmpty)
                  Text(
                    data.vendorName,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                if (data.vendorAddress.isNotEmpty)
                  Text(
                    data.vendorAddress,
                    style: AppFonts.outfit(
                      color: const Color(0xFF7A6A60),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    message,
                    style: AppFonts.outfit(
                      color: ready
                          ? const Color(0xFF00B25C)
                          : const Color(0xFF7A6A60),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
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

  Widget _node(bool active, IconData icon, String title, String time) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Column(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: active ? const Color(0xFFFF5216) : const Color(0xFFEAD8C9),
              shape: BoxShape.circle,
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: const Color(0xFFFF5216).withValues(alpha: 0.35),
                        blurRadius: 10,
                        spreadRadius: 1,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: AppFonts.outfit(
              color: active ? const Color(0xFF2C2520) : const Color(0xFFA59A94),
              fontSize: 8.5,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          if (time.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              time,
              style: AppFonts.outfit(
                color: const Color(0xFFA59A94),
                fontSize: 6.5,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
              // The server's "02 Nov 2026, 12:15 PM" reads left to right, also in Arabic.
              textDirection: TextDirection.ltr,
            ),
          ],
        ],
      ),
    );
  }

  /// Also used by the order details screen.
  ///
  /// [orderCode] (e.g. ORD-001890) is shown in the title and the hint tells the
  /// customer to give the driver the PIN of the order they are receiving: with
  /// several orders in one trip each order has its own PIN.
  static Widget pinCard(String pin, {String orderCode = ''}) {
    final code = orderCode.trim().replaceFirst(RegExp(r'^#'), '');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFFD2BE)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_rounded, color: Color(0xFFFF5216), size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  code.isEmpty
                      ? 'core_tracking_pin_title'.tr
                      : 'core_tracking_pin_for'.trParams({'code': code}),
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  code.isEmpty
                      ? 'core_tracking_pin_hint'.tr
                      : 'core_tracking_pin_receiving'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF8C7D73),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Digits read left to right in Arabic too.
          Text(
            pin,
            textDirection: TextDirection.ltr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: 4,
            ),
          ),
        ],
      ),
    );
  }

  /// Also used by the order details screen.
  static Widget driverCard(BuildContext context, OrderTracking data) {
    final placeholder = Container(
      width: 64,
      height: 64,
      color: const Color(0xFFEAD8C9),
      child: const Icon(Icons.person, color: Colors.white, size: 32),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: !data.hasDriver
          ? Text(
              data.isFinished
                  ? 'core_tracking_no_driver'.tr
                  : 'core_tracking_driver_soon'.tr,
              style: AppFonts.outfit(
                color: const Color(0xFF7A6A60),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            )
          : Row(
              children: [
                ClipOval(
                  child: data.driverImage.isEmpty
                      ? placeholder
                      : Image.network(
                          data.driverImage,
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.driverName.isEmpty
                            ? 'core_tracking_driver'.tr
                            : data.driverName,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFAE00),
                            size: 16,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            data.driverRating > 0
                                ? data.driverRating.toStringAsFixed(1)
                                : 'core_tracking_new'.tr,
                            style: AppFonts.outfit(
                              color: const Color(0xFF2C2520),
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (data.driverReviews > 0)
                            Text(
                              ' ${'core_tracking_reviews'.trParams({'count': '${data.driverReviews}'})}',
                              style: AppFonts.outfit(
                                color: const Color(0xFFA59A94),
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                ChatDriverButton(order: data),
                const SizedBox(width: 10),
                CallDriverButton(order: data),
              ],
            ),
    );
  }
}
