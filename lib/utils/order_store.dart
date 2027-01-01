import 'package:get/get.dart';

import '../views/express/express_stores.dart';
import '../views/grocery/grocery_details_screen.dart';

/// Order types whose store page the app can open from an order's store card:
/// grocery (2), pharmacy (3), water (4) and local store (11). Food orders use
/// their own detail screen and have no tappable store card.
const _openableOrderTypes = {2, 3, 4, 11};

/// True when the store card can open the store: the order list gave the
/// store's id and the order is one of the openable types.
bool canOpenOrderStore({int? vendorId, int? orderType}) =>
    vendorId != null &&
    vendorId > 0 &&
    orderType != null &&
    _openableOrderTypes.contains(orderType);

/// Opens the store an order came from (its menu or products and location).
void openOrderStore({
  required int vendorId,
  required int orderType,
  required String name,
  String image = '',
}) {
  if (orderType == 11) {
    // Local stores reuse the grocery store screen against the local store API.
    Get.to(
      () => GroceryDetailsScreen(
        store: {
          'id': '$vendorId',
          'vendor_id': vendorId,
          'vendorId': vendorId,
          'grocery_id': vendorId,
          'isLocalStore': true,
          'name': name,
          'title': name,
          'image': image,
          'rating': '',
          'dist': '',
          'time': '',
          'discount': '',
          'subtitle': '',
          'address': '',
        },
      ),
    );
    return;
  }
  ExpressStores.open({
    'id': vendorId,
    'vendorType': '$orderType',
    'name': name,
    'image': image,
  });
}
