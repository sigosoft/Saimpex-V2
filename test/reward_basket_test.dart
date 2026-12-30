// LOY-02: a reward basket shows its products and what they are really worth.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/utils/reward_basket.dart';

/// Basket #23 on dev: 1,000 MRU nominal, 500 MRU of pizzas.
Map<String, dynamic> _basket() => {
  'basket_price': '1000.00',
  'items_value': 500,
  'items': [
    {'quantity': 2, 'menu_name_en': 'pizza hut', 'menu_name_fr': null},
    {
      'quantity': '1',
      'menu_name_en': 'Pizza Margherita',
      'menu_name_fr': 'Pizza Marguerite',
    },
  ],
};

void main() {
  Future<void> open(WidgetTester tester, String code) => tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: Locale(code),
      home: const SizedBox(),
    ),
  );

  testWidgets('the value is that of the products, not the nominal price', (
    tester,
  ) async {
    await open(tester, 'en');
    expect(rewardBasketValue(_basket()), contains('500'));
    expect(rewardBasketValue(_basket()), isNot(contains('000')));
    expect(
      rewardBasketValue(_basket()..['items_value'] = 374.5),
      contains('374.50'),
    );
  });

  testWidgets('an unknown value shows nothing, an older server its price', (
    tester,
  ) async {
    await open(tester, 'en');
    expect(rewardBasketValue(_basket()..['items_value'] = null), isEmpty);
    expect(
      rewardBasketValue(_basket()..remove('items_value')),
      contains('1000'),
    );
  });

  testWidgets('products are listed, English when not translated', (
    tester,
  ) async {
    await open(tester, 'en');
    expect(rewardBasketContents(_basket()), [
      '2 × pizza hut',
      '1 × Pizza Margherita',
    ]);
    expect(rewardBasketContents({'items': null}), isEmpty);
  });
}
