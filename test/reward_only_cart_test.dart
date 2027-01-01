// LOY-03: a cart with only reward baskets is not held to the minimum order.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide FormData, Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/controllers/home_controller.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/cart_repository.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/utils/currency.dart';
import 'package:saimpex_v2/views/cart_screen.dart';

const _checkout = 'customer/checkoutV2';
const _basket = {'cart_item_id': 9, 'item_name_en': 'Pizza', 'quantity': 1};
const _milk = {
  'cart_item_id': 1,
  'name': 'Milk',
  'quantity': 1,
  'unit_price': 50,
};

/// The checkouts sent.
final _placed = <Map<String, String>>[];

/// A store with a 150 MRU minimum and a 20 MRU delivery fee, which the server
/// also counts for a reward-only cart. Checkout is refused: the test stops there.
Future<void> _useServer({required List<Object> items}) async {
  SharedPreferences.setMockInitialValues({});
  final session = SessionStore();
  await session.init();
  session.isLoggedIn.value = true;
  _placed.clear();
  final paid = items.isEmpty ? 0 : 50;
  final summary = <String, dynamic>{
    'item_total': paid,
    'delivery_fee': 20,
    'tax': 0,
    'to_pay': paid + 20,
    'min_order_value': 150,
    'min_order_shortfall': 150 - paid,
  };
  final data = <String, Object>{
    'customer/cart/list': {
      'vendor_id': 51,
      'cart_id': 4,
      'items': items,
      'basket_items': [_basket],
    },
    'customer/checkoutSummary': summary,
    'customer/checkoutSummaryV2': summary,
  };
  final client = DioClient(session);
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final checkout = options.path == _checkout;
        if (checkout) {
          _placed.add(Map.fromEntries((options.data as FormData).fields));
        }
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'status': !checkout,
              'data': data[options.path] ?? <String, dynamic>{},
              'message': {
                'message_en': [checkout ? 'Refused' : 'Done'],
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
  Get.put(HomeController());
}

Future<void> _pump(WidgetTester tester, [int times = 10]) async {
  for (var i = 0; i < times; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openCart(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: const Locale('en'),
      home: const CartScreen(isFoodOrGrocery: true),
    ),
  );
  await _pump(tester);
}

/// Pay or Order now, whichever method the cart starts on.
final _pay = find.byWidgetPredicate(
  (w) =>
      w is Text &&
      (w.data == 'orders_order_now'.tr ||
          ((w.data ?? '').startsWith('Pay ') && w.data!.contains('MRU'))),
);

final _reminder = find.text(
  'orders_min_order'.trParams({'amount': mruMoney(150)}),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(Get.reset);

  testWidgets('only a reward: free, and the order is sent', (tester) async {
    await tester.runAsync(() => _useServer(items: []));
    await _openCart(tester);

    expect(find.text('cart_free_delivery'.tr), findsOneWidget);
    expect(find.text(mruMoney(20)), findsNothing);
    await tester.tap(_pay);
    await _pump(tester);
    expect(_reminder, findsNothing);
    expect(_placed, hasLength(1));
    expect(_placed.single['cart_id'], '4');
    // The server refuses online payment (2) for a reward-only cart.
    expect(_placed.single['payment_type'], isNot('2'));
    await _pump(tester, 60);
  });

  testWidgets('a reward with a paid item keeps the minimum', (tester) async {
    await tester.runAsync(() => _useServer(items: [_milk]));
    await _openCart(tester);

    expect(find.text(mruMoney(70)), findsWidgets);
    await tester.tap(_pay);
    await _pump(tester);
    expect(_reminder, findsOneWidget);
    expect(_placed, isEmpty);
    await _pump(tester, 60);
  });
}
