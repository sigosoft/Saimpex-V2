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

/// True when every cart line is a basket redeemed with points
/// (`basket_items` of cart/list), with nothing to pay for.
bool isRewardOnlyCart(List<Map<String, dynamic>> lines) =>
    lines.isNotEmpty && lines.every((line) => line['rewardBasket'] == true);

/// The checkout summary of a reward-only cart as the server places it
/// (LOY-03): 0 MRU, no delivery fee and no minimum order. The summary itself
/// still counts the fee and the store's minimum. Store points and coupons
/// have nothing to take off.
Map<String, dynamic> rewardOnlySummary(Map<String, dynamic> summary) => {
  ...summary,
  'item_total': 0,
  'delivery_fee': 0,
  'tax': 0,
  'coupon_discount': 0,
  'points_discount': 0,
  'to_pay': 0,
  'min_order_shortfall': 0,
  'is_reward_enabled': 0,
};
