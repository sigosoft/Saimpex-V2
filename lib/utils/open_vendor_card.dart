import 'package:get/get.dart';

import '../views/grocery/grocery_details_screen.dart';
import '../views/pharmacy/pharmacy_items_screen.dart';
import '../views/restaurant_details_screen.dart';
import '../views/water/water_supplier_details_screen.dart';

/// Opens a homeHub vendor card on the screen for its store type
/// (`vendorType`: 1 food, 2 grocery, 3 pharmacy, 4 water). The Under 30
/// Minutes list mixes all four, so one fixed screen is wrong for it.
/// Cards without a type open as restaurants, as they always did.
void openVendorCard(Map<String, dynamic> item) {
  final store = {...item, 'name': item['title']};
  final type = int.tryParse('${item['vendorType']}');
  switch (type) {
    case 2:
      Get.to(() => GroceryDetailsScreen(store: store));
    case 3:
      Get.to(() => PharmacyItemsScreen(store: store));
    case 4:
      Get.to(
        () => WaterSupplierDetailsScreen(
          supplier: {...store, 'vendorId': int.tryParse('${item['id']}')},
        ),
      );
    default:
      Get.to(() => RestaurantDetailsScreen(restaurant: item));
  }
}
