// COUPON-02: the coupon sheet lists the coupons of the store on screen.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/views/widgets/coupons_sheet.dart';

final _sent = <RequestOptions>[];

Future<void> _useServer(Object? coupons) async {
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
              'data': coupons,
              'message': {
                'message_en': ['Done'],
              },
            },
          ),
        );
      },
    ),
  );
  Get.put<OrderRepository>(OrderRepository(client));
}

Future<List<String?>> _openSheet(WidgetTester tester, String language) async {
  final picked = <String?>[];
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: Locale(language),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              picked.add(await showCouponsSheet(context, vendorId: 51)),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return picked;
}

void main() {
  tearDown(Get.reset);

  testWidgets('asks for the store on screen and returns the code', (
    tester,
  ) async {
    await tester.runAsync(
      () => _useServer([
        {
          'code': '0102',
          'name_en': 'Test',
          'type': 1,
          'discount_value': '110.00',
          'valid_upto': '2027-01-31',
        },
      ]),
    );
    final picked = await _openSheet(tester, 'en');
    expect(_sent.single.queryParameters, {'vendor_id': 51});
    expect(find.text('110 MRU off'), findsOneWidget);
    expect(find.text('Valid until 2027-01-31'), findsOneWidget);
    await tester.tap(find.text('0102'));
    await tester.pumpAndSettle();
    expect(picked, ['0102']);
  });

  for (final (language, text) in [
    ('en', 'If you have a code'),
    ('fr', 'Si vous avez un code'),
    ('ar', 'إذا كان لديك رمز'),
  ]) {
    testWidgets('empty list says a code can be typed ($language)', (
      tester,
    ) async {
      await tester.runAsync(() => _useServer(const []));
      await _openSheet(tester, language);
      expect(find.textContaining(text), findsOneWidget);
    });
  }

  test('no store: the server decides from the cart', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _useServer(const []);
    await Get.find<OrderRepository>().coupons('en');
    expect(_sent.single.queryParameters, isEmpty);
  });
}
