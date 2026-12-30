// LOY-07: the benefits of a loyalty tier do something when tapped.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/food_repository.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/utils/tier_benefits.dart';
import 'package:saimpex_v2/views/category_screen.dart';
import 'package:saimpex_v2/views/pay_later_screen.dart';
import 'package:saimpex_v2/views/widgets/tier_benefits_row.dart';

final _sent = <RequestOptions>[];

Future<void> _useServer() async {
  SharedPreferences.setMockInitialValues({});
  final session = SessionStore();
  await session.init();
  final client = DioClient(session);
  _sent.clear();
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        _sent.add(options);
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'status': true,
              'data': <String, dynamic>{},
              'message': {
                'message_en': ['Done'],
              },
            },
          ),
        );
      },
    ),
  );
  Get.put<FoodRepository>(FoodRepository(client));
  Get.put<OrderRepository>(OrderRepository(client));
}

Future<void> _show(
  WidgetTester tester,
  List<String> benefits, {
  String language = 'en',
}) => tester.pumpWidget(
  GetMaterialApp(
    translations: AppTranslations(),
    locale: Locale(language),
    home: Scaffold(body: TierBenefitsRow(benefits: benefits)),
  ),
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  // Not pumpAndSettle: the pages opened show endless loading animations.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  tearDown(Get.reset);

  test('a benefit is recognised in any of the three languages', () {
    for (final label in ['Offers', ' offers ', 'Offres', 'عروض']) {
      expect(tierBenefitOf(label), TierBenefit.offers, reason: label);
    }
    expect(tierBenefitOf('Livraison gratuite'), TierBenefit.freeDelivery);
    expect(tierBenefitOf('الدفع بعد التوصيل'), TierBenefit.payAfterDelivery);
    expect(tierBenefitOf('Priorité'), TierBenefit.priority);
    expect(tierBenefitOf('Birthday gift'), isNull);
  });

  testWidgets('Offers opens the food list with only the offers', (
    tester,
  ) async {
    await tester.runAsync(_useServer);
    // Dev holds the French word as the English text.
    await _show(tester, ['Offres']);
    expect(find.text('Offers'), findsOneWidget);
    await _tap(tester, 'Offers');
    expect(find.byType(CategoryScreen), findsOneWidget);
    final searches = [
      for (final request in _sent)
        if (request.path.contains('restaurantSearchV2')) request.data as Map,
    ];
    expect(searches.single['offers'], '1');
    expect(_sent.where((r) => r.path.contains('restaurantHomeV2')), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Pay After Delivery opens Pay Later', (tester) async {
    await tester.runAsync(_useServer);
    await _show(tester, ['Pay After Delivery']);
    await _tap(tester, 'Pay After Delivery');
    expect(find.byType(PayLaterScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final (language, title, words) in [
    ('en', 'Free Delivery', 'taken off at checkout'),
    ('fr', 'Livraison gratuite', 'retirés au paiement'),
    ('ar', 'توصيل مجاني', 'تُخصم عند الدفع'),
  ]) {
    testWidgets('Free Delivery says how it works ($language)', (tester) async {
      await _show(tester, [title], language: language);
      await _tap(tester, title);
      expect(find.textContaining(words), findsOneWidget);
    });
  }

  testWidgets('benefits without a page are plain labels', (tester) async {
    await _show(tester, ['Priority', 'Birthday gift']);
    for (final well in tester.widgetList<InkWell>(find.byType(InkWell))) {
      expect(well.onTap, isNull);
    }
    expect(find.text('Birthday gift'), findsOneWidget);
  });

  testWidgets('four benefits fit a phone, two to a row', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _show(tester, [
      'Livraison gratuite',
      'Paiement après livraison',
      'Offres',
      'Priorité',
    ], language: 'fr');
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Livraison gratuite'), top('Paiement après livraison'));
    expect(top('Offres'), greaterThan(top('Livraison gratuite')));
    expect(tester.takeException(), isNull);
  });
}
