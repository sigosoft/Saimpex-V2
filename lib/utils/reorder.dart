import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/home_controller.dart';
import '../core/network/api_exception.dart';
import '../core/network/api_message.dart';
import '../models/cart_repository.dart';
import '../models/grocery_repository.dart';
import '../models/order_repository.dart';
import '../models/water_repository.dart';
import '../views/cart_screen.dart';
import '../widgets/replace_cart_item_dialog.dart';
import 'api_language.dart';
import 'guest_gate.dart';
import 'toast_helper.dart';

/// Order types the cart can take back (backend VerticalTypes).
const int _food = 1;
const int _grocery = 2;
const int _pharmacy = 3;
const int _water = 4;
const int _localStore = 11;

/// Whether [orderType] can go back in a cart. The server sends `can_reorder`
/// for every delivered or cancelled order, also courier, laundry and the other
/// services, so the Reorder button asks this too.
bool isReorderableType(int orderType) =>
    const {_food, _grocery, _pharmacy, _water, _localStore}.contains(orderType);

/// One line of a past order, in the shape its cart's add call takes.
class _ReorderLine {
  final int productId;
  final int quantity;
  final double unitPrice;
  final List<int> optionIds;
  final List<int> extraIds;

  const _ReorderLine({
    required this.productId,
    required this.quantity,
    this.unitPrice = 0,
    this.optionIds = const [],
    this.extraIds = const [],
  });
}

int _int(dynamic value) => int.tryParse('${value ?? ''}') ?? 0;

/// A reorder is running: a second tap would fill the cart twice.
bool _reordering = false;

void _openLoading() => Get.dialog(
  const PopScope(
    canPop: false,
    child: Center(child: CircularProgressIndicator()),
  ),
  barrierDismissible: false,
);

/// Not Get.back(): with a toast open that only closes the toast, and the
/// loading dialog can't be closed by the customer.
void _closeLoading() {
  if (Get.isDialogOpen ?? false) Get.key.currentState?.pop();
}

/// Puts a delivered or cancelled order's items back in the cart and opens it.
///
/// Built from existing endpoints, no reorder API: the items come from
/// `catalog/orderDetail` (food: variant, options, add-ons) or `orderDetails`
/// (grocery, pharmacy, water, local store: product id), and go in through the same add
/// calls the store pages use, so prices, stock and hidden items are checked by
/// the server as usual. A cart holding something else is replaced after the
/// customer agrees.
Future<void> reorderOrder(
  BuildContext context, {
  required int orderId,
  required int orderType,
  required int vendorId,
  String vendorName = '',
}) async {
  if (_reordering || !GuestGate.ensureLoggedIn()) return;
  if (orderId < 1 || vendorId < 1 || !isReorderableType(orderType)) {
    showAppToast('core_reorder_unsupported'.tr);
    return;
  }

  final language = apiLanguageCode();
  final cart = Get.find<CartRepository>();

  // Anything already in the cart would mix with (or block) the reorder.
  var existingStore = '';
  var existingCount = 0;
  _reordering = true;
  _openLoading();
  try {
    final totals = await cart.fetchCartTotals(language);
    existingStore = totals.cartName.trim();
    existingCount = totals.count;
  } catch (_) {
  } finally {
    _reordering = false;
    _closeLoading();
  }
  if (existingCount > 0) {
    if (!context.mounted) return;
    final replace = await ReplaceCartItemDialog.show(
      context: context,
      currentCartRestaurant: existingStore,
      newRestaurant: vendorName,
    );
    if (replace != true || _reordering) return;
  }

  _reordering = true;
  _openLoading();
  try {
    await _refillCart(cart, orderId, orderType, vendorId, language);
  } catch (_) {
    // The customer can't close the loading dialog, so no error may leave it.
    _closeLoading();
    rethrow;
  } finally {
    _reordering = false;
  }
}

/// Swaps the cart's content for the order's items and opens the cart. Closes
/// the loading dialog on every return.
Future<void> _refillCart(
  CartRepository cart,
  int orderId,
  int orderType,
  int vendorId,
  String language,
) async {
  final List<_ReorderLine> lines;
  try {
    lines = await _orderLines(orderId, orderType, language);
  } on ApiException catch (error) {
    _closeLoading();
    showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    return;
  }
  if (lines.isEmpty) {
    _closeLoading();
    showAppToast('core_reorder_none'.tr);
    return;
  }

  try {
    // Both carts: the general replace call leaves restaurant lines alone.
    await cart.replaceCart(language);
    await cart.clearCatalogCart(language: language);
  } on ApiException catch (error) {
    _closeLoading();
    showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    return;
  }
  if (Get.isRegistered<HomeController>()) {
    Get.find<HomeController>().clearCart();
  }

  var added = 0;
  String? firstError;
  for (final line in lines) {
    try {
      await _addLine(line, orderType, vendorId, language);
      added++;
    } on ApiException catch (error) {
      firstError ??= error.message;
    }
  }

  await _refreshCartBar(language);
  _closeLoading();

  if (added == 0) {
    showAppToast(
      firstError ?? 'core_reorder_none'.tr,
      backgroundColor: const Color(0xFFEF4444),
    );
    return;
  }
  showAppToast(
    added == lines.length ? 'core_reorder_done'.tr : 'core_reorder_partial'.tr,
    backgroundColor: const Color(0xFFFF5216),
  );
  Get.to(() => const CartScreen(isFoodOrGrocery: true));
}

Future<List<_ReorderLine>> _orderLines(
  int orderId,
  int orderType,
  String language,
) async {
  final orders = Get.find<OrderRepository>();
  if (orderType == _food) {
    final detail = await orders.catalogOrderDetail(
      orderId: orderId,
      language: language,
    );
    final items = detail['items'] is List ? detail['items'] as List : const [];
    return [
      for (final raw in items)
        if (asJsonMap(raw) case final item? when _int(item['variant_id']) > 0)
          _ReorderLine(
            productId: _int(item['variant_id']),
            quantity: _int(item['quantity']).clamp(1, 999),
            optionIds: [
              for (final o
                  in (item['options'] is List
                      ? item['options'] as List
                      : const []))
                if (_int(asJsonMap(o)?['option_id']) > 0)
                  _int(asJsonMap(o)?['option_id']),
            ],
            extraIds: [
              for (final e
                  in (item['extras'] is List
                      ? item['extras'] as List
                      : const []))
                if (_int(asJsonMap(e)?['extra_id']) > 0)
                  _int(asJsonMap(e)?['extra_id']),
            ],
          ),
    ];
  }
  final detail = await orders.orderDetails(
    orderId: orderId,
    language: language,
  );
  final order = asJsonMap(detail['order']) ?? detail;
  final rawItems = order['items'] ?? detail['items'];
  final items = rawItems is List ? rawItems : const [];
  return [
    for (final raw in items)
      if (asJsonMap(raw) case final item? when _int(item['product_id']) > 0)
        _ReorderLine(
          productId: _int(item['product_id']),
          quantity: _int(item['quantity']).clamp(1, 999),
          unitPrice: double.tryParse('${item['unit_price'] ?? ''}') ?? 0,
        ),
  ];
}

Future<void> _addLine(
  _ReorderLine line,
  int orderType,
  int vendorId,
  String language,
) async {
  switch (orderType) {
    case _food:
      await Get.find<CartRepository>().addCatalogItem(
        restaurantId: vendorId,
        variantId: line.productId,
        quantity: line.quantity,
        optionIds: line.optionIds,
        extraIds: line.extraIds,
        language: language,
      );
    case _grocery:
      await Get.find<GroceryRepository>().addGroceryCartItem(
        groceryId: vendorId,
        productId: line.productId,
        quantity: line.quantity,
        unitPrice: line.unitPrice,
        language: language,
      );
    case _localStore:
      await Get.find<GroceryRepository>(
        tag: GroceryRepository.localStoreTag,
      ).addGroceryCartItem(
        groceryId: vendorId,
        productId: line.productId,
        quantity: line.quantity,
        unitPrice: line.unitPrice,
        language: language,
      );
    case _pharmacy:
      await Get.find<CartRepository>().addPharmacyItem(
        pharmacyId: vendorId,
        productId: line.productId,
        quantity: line.quantity,
        language: language,
      );
    case _water:
      await Get.find<WaterRepository>().addToCart(
        waterVendorId: vendorId,
        productId: line.productId,
        quantity: line.quantity,
        language: language,
      );
  }
}

/// Count and amount for the cart bar, from the server.
Future<void> _refreshCartBar(String language) async {
  if (!Get.isRegistered<HomeController>()) return;
  try {
    final totals = await Get.find<CartRepository>().fetchCartTotals(language);
    final controller = Get.find<HomeController>();
    controller.cartItemCount.value = totals.count;
    controller.cartAmount.value = totals.amount;
  } catch (_) {}
}
