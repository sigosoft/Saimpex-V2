// Buttons that send a request show a spinner, ignore a second tap while it
// runs, and work again when it fails.

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/controllers/home_controller.dart';
import 'package:saimpex_v2/controllers/service_booking_draft.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/cart_repository.dart';
import 'package:saimpex_v2/models/chat_repository.dart';
import 'package:saimpex_v2/models/food_repository.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/models/profile_repository.dart';
import 'package:saimpex_v2/models/service_repository.dart';
import 'package:saimpex_v2/utils/reorder.dart';
import 'package:saimpex_v2/views/account_screen.dart';
import 'package:saimpex_v2/views/app_preferences_screen.dart';
import 'package:saimpex_v2/views/cart_screen.dart';
import 'package:saimpex_v2/views/login_screen.dart';
import 'package:saimpex_v2/views/messages_screen.dart';
import 'package:saimpex_v2/views/restaurant_details_screen.dart';
import 'package:saimpex_v2/views/rewards_referral_screen.dart';
import 'package:saimpex_v2/widgets/button_spinner.dart';
import 'package:saimpex_v2/widgets/reschedule_booking.dart';

/// Every request sent, by path.
final _sent = <String>[];

/// What each path answers; an empty map when missing.
final _data = <String, Object>{};

/// Requests to these paths wait until [_answer].
final _held = <String, List<Completer<bool>>>{};

int _count(String path) => _sent.where((p) => p == path).length;

Future<void> _useServer() async {
  SharedPreferences.setMockInitialValues({});
  final session = SessionStore();
  await session.init();
  session.isLoggedIn.value = true;
  _sent.clear();
  _data.clear();
  _held.clear();
  final client = DioClient(session);
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final path = options.path;
        _sent.add(path);
        var ok = true;
        final waiting = _held[path];
        if (waiting != null) {
          final answer = Completer<bool>();
          waiting.add(answer);
          ok = await answer.future;
        }
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'status': ok,
              'data': _data[path] ?? <String, dynamic>{},
              'message': {
                'message_en': [ok ? 'Done' : 'Refused'],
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
  Get.put<ChatRepository>(ChatRepository(client));
  Get.put<FoodRepository>(FoodRepository(client));
  Get.put<OrderRepository>(OrderRepository(client));
  Get.put<ServiceRepository>(ServiceRepository(client));
  Get.put<ProfileRepository>(ProfileRepository(client));
}

void _hold(String path) => _held[path] = [];

/// Answers the waiting requests of [path] and lets the screen settle.
Future<void> _answer(WidgetTester tester, String path, {bool ok = true}) async {
  for (final answer in _held[path]!) {
    if (!answer.isCompleted) answer.complete(ok);
  }
  await _settle(tester);
}

/// Lets a tapped request leave, well before the full-screen loader (250 ms).
Future<void> _leave(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

/// Not pumpAndSettle: a spinner never settles.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(1200, 6000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: const Locale('en'),
      home: home,
    ),
  );
  await _settle(tester);
}

/// Lets toasts close before the test ends.
Future<void> _finish(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

void main() {
  tearDown(Get.reset);

  testWidgets('push switch: one request at a time, back on failure', (
    tester,
  ) async {
    const path = 'customer/notification/preference';
    await tester.runAsync(_useServer);
    await _open(tester, const AppPreferencesScreen());
    _sent.clear();
    _hold(path);
    final push = find.byType(Switch).first;
    final before = tester.widget<Switch>(push).value;

    await tester.tap(push);
    await tester.tap(push);
    await _leave(tester);
    expect(_count(path), 1);
    expect(tester.widget<Switch>(push).value, !before);

    await _answer(tester, path, ok: false);
    expect(tester.widget<Switch>(push).value, before);

    await tester.tap(push);
    await _leave(tester);
    expect(_count(path), 2);
    await _answer(tester, path);
    expect(tester.widget<Switch>(push).value, !before);
    await _finish(tester);
  });

  testWidgets('reward basket: two taps redeem it once, a refusal frees it', (
    tester,
  ) async {
    const path = 'customer/redeemBasket';
    await tester.runAsync(_useServer);
    _data['customer/rewardList'] = {
      'data': [
        {
          'id': 7,
          'vendor_id': 51,
          'can_redeem': true,
          'basket_redeem_points': 100,
          'user_points': 500,
          'name_en': 'Pizza basket',
        },
      ],
    };
    await _open(tester, const RewardsReferralScreen());
    _hold(path);
    final redeem = find.text('core_rewards_redeem'.tr);
    expect(redeem, findsOneWidget);

    await tester.tap(redeem);
    await tester.tap(redeem);
    await _leave(tester);
    expect(_count(path), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);

    await _answer(tester, path, ok: false);
    expect(find.byType(ButtonSpinner), findsNothing);
    await tester.tap(redeem);
    await _leave(tester);
    expect(_count(path), 2);

    // Left while it runs: no error, and the cart does not open over the app.
    await tester.pumpWidget(const GetMaterialApp(home: Text('elsewhere')));
    await _answer(tester, path);
    expect(tester.takeException(), isNull);
    expect(find.byType(CartScreen), findsNothing);
    await _finish(tester);
  });

  testWidgets('chat bin: spinner while deleting, bin back on failure', (
    tester,
  ) async {
    const path = 'customer/chat/deleteConversation';
    await tester.runAsync(_useServer);
    _data['customer/chat/allConversations'] = [
      {
        'id': 3,
        'vendor_id': 51,
        'vendor': {'name': 'Majlis'},
      },
    ];
    await _open(tester, const MessagesScreen());
    _hold(path);
    final bin = find.byIcon(Icons.delete_outline_rounded);
    expect(bin, findsOneWidget);

    Future<void> confirmDelete() async {
      await tester.tap(bin);
      await _settle(tester);
      await tester.tap(find.text('core_addresses_delete'.tr));
      await _settle(tester);
    }

    await confirmDelete();
    expect(_count(path), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    await tester.tap(find.byType(ButtonSpinner));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsNothing);

    await _answer(tester, path, ok: false);
    expect(find.byType(ButtonSpinner), findsNothing);
    expect(bin, findsOneWidget);

    await confirmDelete();
    expect(_count(path), 2);
    await _answer(tester, path);
    expect(bin, findsNothing);
    await _finish(tester);
  });

  testWidgets('reorder: loader at once, a second tap starts nothing', (
    tester,
  ) async {
    const cart = 'customer/cart/list';
    const detail = 'customer/orderDetails';
    await tester.runAsync(_useServer);
    late BuildContext screen;
    await _open(
      tester,
      Builder(
        builder: (context) {
          screen = context;
          return const Text('orders');
        },
      ),
    );
    _hold(cart);
    void reorder() =>
        reorderOrder(screen, orderId: 9, orderType: 2, vendorId: 51);

    reorder();
    reorder();
    await _leave(tester);
    expect(_count(cart), 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    _hold(detail);
    await _answer(tester, cart);
    expect(_count(detail), 1);
    await _answer(tester, detail, ok: false);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('orders'), findsOneWidget);

    // Free again after the failure.
    reorder();
    await _leave(tester);
    expect(_count(cart), 2);
    await _answer(tester, cart);
    await _answer(tester, detail, ok: false);
    await _finish(tester);
  });

  testWidgets('cart: Apply and Pay show a spinner and send one request', (
    tester,
  ) async {
    const apply = 'customer/applyCoupon';
    const checkout = 'customer/checkoutV2';
    await tester.runAsync(_useServer);
    Get.put(HomeController());
    _data['customer/cart/list'] = {
      'vendor_id': 51,
      'cart_id': 4,
      'items': [
        {'cart_item_id': 1, 'name': 'Milk', 'quantity': 1, 'unit_price': 50},
      ],
    };
    await _open(tester, const CartScreen(isFoodOrGrocery: true));

    _hold(apply);
    await tester.enterText(
      find.widgetWithText(TextField, 'orders_enter_coupon'.tr),
      'SAVE10',
    );
    final applyButton = find.text('orders_apply'.tr);
    await tester.tap(applyButton);
    await tester.tap(applyButton);
    await _leave(tester);
    expect(_count(apply), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    await _answer(tester, apply, ok: false);
    expect(find.byType(ButtonSpinner), findsNothing);
    expect(applyButton, findsOneWidget);

    _hold(checkout);
    // Cash or wallet, whichever the cart starts on.
    final pay = find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data == 'orders_order_now'.tr ||
              (w.data ?? '').startsWith('Pay ') &&
                  (w.data ?? '').contains('MRU')),
    );
    expect(pay, findsOneWidget);
    await tester.tap(pay);
    await tester.tap(pay);
    await _leave(tester);
    expect(_count(checkout), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    await _answer(tester, checkout, ok: false);
    expect(find.byType(ButtonSpinner), findsNothing);

    await tester.tap(pay);
    await _leave(tester);
    expect(_count(checkout), 2);
    await _answer(tester, checkout, ok: false);
    await _finish(tester);
  });

  testWidgets('restaurant: + shows a spinner until the new count is there', (
    tester,
  ) async {
    const update = 'customer/catalog/cart/update';
    const list = 'customer/catalog/cart/list';
    Map<String, dynamic> cartOf(int quantity) => {
      'vendor': {'id': 51, 'name': 'Majlis'},
      'vendor_id': 51,
      'items': [
        {
          'cart_item_id': 1,
          'menu_id': 8,
          'name': 'Pizza',
          'quantity': quantity,
          'unit_price': 50,
        },
      ],
    };
    await tester.runAsync(_useServer);
    Get.put(HomeController());
    _data['customer/restaurant/details'] = {'id': 51, 'name': 'Majlis'};
    _data['customer/restaurant/items/search'] = {
      'menus': {
        'data': [
          {'id': 8, 'menu_id': 8, 'name': 'Pizza', 'price': 50},
          {'id': 9, 'menu_id': 9, 'name': 'Salad', 'price': 30},
        ],
      },
    };
    _data[list] = cartOf(2);
    await _open(
      tester,
      const RestaurantDetailsScreen(restaurant: {'id': 51, 'title': 'Majlis'}),
    );
    expect(find.text('2'), findsOneWidget);

    _hold(update);
    final plus = find.byIcon(Icons.add_rounded);
    await tester.tap(plus);
    await tester.tap(plus);
    await _leave(tester);
    expect(_count(update), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);

    // Saved, but the card still has the old count: busy until it is new.
    _data[list] = cartOf(3);
    _hold(list);
    await _answer(tester, update);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    await tester.tap(plus);
    await _leave(tester);
    expect(_count(update), 1);
    await _answer(tester, list);
    expect(find.byType(ButtonSpinner), findsNothing);
    expect(find.text('3'), findsOneWidget);

    // Refused: free again.
    _held.remove(list);
    await tester.tap(plus);
    await _leave(tester);
    expect(_count(update), 2);
    await _answer(tester, update, ok: false);
    expect(find.byType(ButtonSpinner), findsNothing);

    // ADD on the other card: its sizes load first, once, with a spinner.
    const sizes = 'customer/restaurant/getMenuItemVariants';
    _hold(sizes);
    final add = find.text('core_restaurant_add'.tr);
    await tester.tap(add);
    await tester.tap(add);
    await _leave(tester);
    expect(_count(sizes), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    await tester.pumpWidget(const GetMaterialApp(home: Text('elsewhere')));
    await _answer(tester, sizes);
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });

  testWidgets('delete account: the sheet waits, a refusal keeps the session', (
    tester,
  ) async {
    const path = 'customer/delete';
    await tester.runAsync(_useServer);
    Get.put(HomeController());
    await _open(tester, const AccountScreen());
    _hold(path);

    Future<void> openSheet() async {
      await tester.tap(find.byIcon(Icons.more_vert_rounded));
      await _settle(tester);
      await tester.tap(find.text('core_account_delete_account'.tr).last);
      await _settle(tester);
    }

    await openSheet();
    final yes = find.text('core_account_yes'.tr);
    final question = find.text('core_account_delete_confirm'.tr);
    await tester.tap(yes);
    await tester.tap(yes);
    await _leave(tester);
    expect(_count(path), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    // No, a tap outside, a drag and Back wait too.
    await tester.tap(find.text('core_account_no'.tr));
    await tester.tapAt(const Offset(20, 20));
    await tester.drag(question, const Offset(0, 500), warnIfMissed: false);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(ButtonSpinner), findsOneWidget);

    await _answer(tester, path, ok: false);
    expect(yes, findsNothing);
    expect(find.byType(LoginScreen), findsNothing);
    expect(find.byType(AccountScreen), findsOneWidget);

    await openSheet();
    await tester.tap(yes);
    await _leave(tester);
    expect(_count(path), 2);
    await _answer(tester, path);
    expect(find.byType(LoginScreen), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('reschedule: spinner after a slot is picked, one request', (
    tester,
  ) async {
    const path = 'customer/service/reschedule';
    await tester.runAsync(_useServer);
    ServiceBookingDraft.vendorId = 51;
    addTearDown(() => ServiceBookingDraft.vendorId = null);
    final day = DateTime.now().add(const Duration(days: 1));
    final start = DateTime(day.year, day.month, day.day, 8);
    _data['customer/serviceSlots'] = {
      'slots': [
        {
          'start': '$start',
          'end': '${start.add(const Duration(hours: 2))}',
          'available': true,
        },
      ],
    };
    var done = 0;
    await _open(
      tester,
      Scaffold(
        body: RescheduleBookingButton(apiOrderId: 5, onDone: () => done++),
      ),
    );
    _hold(path);

    Future<void> pickSlot() async {
      await tester.tap(find.text('svc_reschedule'.tr));
      await _settle(tester);
      expect(find.byType(ButtonSpinner), findsNothing);
      await tester.tap(find.text('svc_tomorrow'.tr));
      await _settle(tester);
      await tester.tap(find.text('8-10 AM'));
      await _settle(tester);
      await tester.tap(find.text('svc_continue'.tr));
      await _settle(tester);
    }

    await pickSlot();
    expect(_count(path), 1);
    expect(find.byType(ButtonSpinner), findsOneWidget);
    await _answer(tester, path, ok: false);
    expect(find.byType(ButtonSpinner), findsNothing);
    expect(done, 0);

    await pickSlot();
    expect(_count(path), 2);
    await _answer(tester, path);
    expect(done, 1);
    await _finish(tester);
  });
}
