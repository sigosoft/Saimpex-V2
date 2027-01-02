// Reorder on a local store order puts its items back in the local store cart.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/controllers/home_controller.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/cart_repository.dart';
import 'package:saimpex_v2/models/grocery_repository.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/utils/reorder.dart';
import 'package:saimpex_v2/views/cart_screen.dart';

/// The add-to-cart calls sent: path and body.
final _added = <(String, Map)>[];

Future<void> _useServer() async {
  SharedPreferences.setMockInitialValues({});
  final session = SessionStore();
  await session.init();
  session.isLoggedIn.value = true;
  _added.clear();
  final client = DioClient(session);
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path.endsWith('/add')) {
          _added.add((options.path, options.data as Map));
        }
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'status': true,
              'data': options.path == 'customer/orderDetails'
                  ? <String, dynamic>{
                      'order': {
                        'items': [
                          {'product_id': 71, 'quantity': 2, 'unit_price': 40},
                          {'product_id': 72, 'quantity': 1, 'unit_price': 15},
                        ],
                      },
                    }
                  : <String, dynamic>{},
              'message': {
                'message_en': ['Done'],
              },
            },
          ),
          true,
        );
      },
    ),
  );
  Get.put<SessionStore>(session);
  Get.put<DioClient>(client);
  Get.put<CartRepository>(CartRepository(client));
  Get.put<OrderRepository>(OrderRepository(client));
  Get.put<GroceryRepository>(GroceryRepository(client));
  Get.put<GroceryRepository>(
    GroceryRepository.localStore(client),
    tag: GroceryRepository.localStoreTag,
  );
  Get.put(HomeController());
}

void main() {
  tearDown(Get.reset);

  testWidgets('a local store order goes back in the local store cart', (
    tester,
  ) async {
    await _useServer();
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                reorderOrder(context, orderId: 5, orderType: 11, vendorId: 60),
            child: const Text('Reorder'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Reorder'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(_added.map((call) => call.$1), [
      'customer/cart/localStore/add',
      'customer/cart/localStore/add',
    ]);
    expect(_added.first.$2, containsPair('local_store_id', '60'));
    expect(_added.first.$2, containsPair('product_id', '71'));
    expect(_added.first.$2, containsPair('quantity', '2'));
    expect(_added.last.$2, containsPair('product_id', '72'));
    expect(find.byType(CartScreen), findsOneWidget);
  });

  test('only types with a cart offer Reorder', () {
    expect([1, 2, 3, 4, 11].every(isReorderableType), isTrue);
    expect([0, 5, 6, 7, 8, 9, 10].any(isReorderableType), isFalse);
  });
}
