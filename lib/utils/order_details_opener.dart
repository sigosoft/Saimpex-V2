import 'package:flutter/material.dart' show Color;
import 'package:get/get.dart';

import '../core/network/api_exception.dart';
import '../models/order_repository.dart';
import '../views/courier/courier_order_detail_screen.dart';
import '../views/order_detail_screen.dart';
import '../views/pharmacy/pharmacy_item_order_detail_screen.dart';
import '../views/water/water_order_details_screen.dart';
import 'api_language.dart';
import 'guest_gate.dart';
import 'toast_helper.dart';

/// Opens the Order Details page for an order given only by its list entry
/// (order id, code, vendor type), the same page My Orders opens from
/// "View Order Status & Details". Used by the Home "Recent Orders" cards.
///
/// Order types (backend VerticalTypes): 1 food, 2 grocery, 3 pharmacy,
/// 4 water, 5 courier, 11 local store. Other types (laundry, car wash,
/// gas, ...) are bookings with their own screen, so they show a message.
Future<void> openOrderDetails({
  required int orderId,
  required String orderCode,
  required int orderType,
  int vendorId = 0,
  String storeName = '',
}) async {
  if (!GuestGate.ensureLoggedIn()) return;
  if (orderId < 1) {
    showAppToast('orders_details_unavailable'.tr);
    return;
  }
  switch (orderType) {
    case 1:
      try {
        final detail = await Get.find<OrderRepository>().catalogOrderDetail(
          orderId: orderId,
          language: apiLanguageCode(),
        );
        final code = detail['order_code'];
        if (code == null) {
          showAppToast('orders_details_unavailable'.tr);
          return;
        }
        Get.to(() => OrderDetailScreen(orderId: '$code', detail: detail));
      } on ApiException catch (error) {
        showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
      }
    case 5:
      Get.to(
        () => CourierOrderDetailScreen(orderId: orderCode, apiOrderId: orderId),
      );
    case 4:
      Get.to(
        () => WaterOrderDetailsScreen(orderId: orderCode, apiOrderId: orderId),
      );
    case 2:
    case 3:
    case 11:
      Get.to(
        () => PharmacyItemOrderDetailScreen(
          orderId: orderCode,
          apiOrderId: orderId,
          storeName: storeName.isEmpty ? null : storeName,
          vendorId: vendorId > 0 ? vendorId : null,
          orderType: orderType,
        ),
      );
    default:
      showAppToast('orders_details_unavailable'.tr);
  }
}
