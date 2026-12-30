import 'package:get/get.dart';

import 'api_language.dart';
import 'currency.dart';

/// What a rewardList basket is worth: its products at their own prices
/// (`items_value`). The basket's own price is a nominal amount typed by the
/// admin and can be wrong, so it is only used when an older server does not
/// send `items_value`. A null `items_value` means the server can't tell:
/// nothing is shown.
String rewardBasketValue(Map<String, dynamic> basket) {
  final key = basket.containsKey('items_value')
      ? 'items_value'
      : 'basket_price';
  final value = num.tryParse('${basket[key] ?? ''}') ?? 0;
  if (value <= 0) return '';
  return 'core_rewards_basket_value'.trParams({'amount': moneyText(value)});
}

/// The basket's products in the app language: "2 × pizza hut".
List<String> rewardBasketContents(Map<String, dynamic> basket) {
  final items = basket['items'];
  if (items is! List) return const [];
  final language = apiLanguageCode();
  final lines = <String>[];
  for (final item in items.whereType<Map>()) {
    var name = '${item['menu_name_$language'] ?? ''}'.trim();
    if (name.isEmpty) name = '${item['menu_name_en'] ?? ''}'.trim();
    if (name.isEmpty) continue;
    final quantity = int.tryParse('${item['quantity']}') ?? 1;
    lines.add('$quantity × $name');
  }
  return lines;
}
