// Cancelling a local store order in My Orders shows it as cancelled at once.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/grocery_repository.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/views/my_orders_screen.dart';

Future<void> _useServer() async {
  SharedPreferences.setMockInitialValues({});
  final session = SessionStore();
  await session.init();
  session.isLoggedIn.value = true;
  var cancelled = false;
  final client = DioClient(session);
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        if (options.path == 'customer/cancelOrder') cancelled = true;
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'status': true,
              'data': options.path == 'customer/orders/localStore'
                  ? <String, dynamic>{
                      'current_page': 1,
                      'last_page': 1,
                      'data': [
                        {
                          'order_id': 5,
                          'order_code': 'ORD-5',
                          'vendor_id': 60,
                          'vendor_name': 'Librairie',
                          'order_type': 11,
                          'status': cancelled ? 10 : 1,
                          'status_text': cancelled ? 'Cancelled' : 'Placed',
                          'can_reorder': cancelled ? 1 : 0,
                          'total': 930,
                        },
                      ],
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
  Get.put<OrderRepository>(OrderRepository(client));
  Get.put<GroceryRepository>(
    GroceryRepository.localStore(client),
    tag: GroceryRepository.localStoreTag,
  );
}

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  tearDown(Get.reset);

  testWidgets('a cancelled local store order stops saying Placed', (
    tester,
  ) async {
    await _useServer();
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en'),
        home: const MyOrdersScreen(),
      ),
    );
    await _pump(tester);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Reorder'), findsNothing);

    await tester.tap(find.text('Cancel'));
    await _pump(tester);
    await tester.tap(find.text('core_cancel_reason_changed_mind'.tr));
    await _pump(tester);
    // The sheet's title and its button have the same text.
    await tester.tap(find.text('core_cancel_order_title'.tr).last);
    await _pump(tester);
    // Back from the "Order cancelled" page that opens over the list.
    Get.back<void>();
    await _pump(tester);

    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Reorder'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await _pump(tester);
  });
}
