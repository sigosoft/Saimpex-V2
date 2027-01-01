// Vendor test of 1 Jan 2027: a substitution request only showed in My Orders,
// and a cancelled cash booking said the money was refunded.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/l10n/app_locale.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/views/booking_cancelled_success_screen.dart';
import 'package:saimpex_v2/views/widgets/pending_changes_notice.dart';

class _Orders extends GetxService implements OrderRepository {
  _Orders(this.answer);
  Map<String, dynamic> answer;

  @override
  Future<Map<String, dynamic>> substitutions({
    required int orderId,
    required String language,
  }) async => answer;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(WidgetTester tester, Widget child, String lang) async {
  SharedPreferences.setMockInitialValues({'app_language': lang});
  await AppLocale.load();
  Get.clearTranslations();
  Get.addTranslations(AppTranslations().keys);
  Get.locale = AppLocale.locale;
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: AppLocale.locale,
      home: child,
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  tearDown(Get.reset);

  for (final lang in ['en', 'fr', 'ar']) {
    testWidgets('a waiting substitution shows with a button ($lang)', (
      tester,
    ) async {
      Get.put<OrderRepository>(
        _Orders({
          'amount_due': '0.00',
          'substitutions': [
            {'id': 1, 'status': 'pending'},
          ],
        }),
      );
      await _pump(
        tester,
        const Scaffold(body: PendingChangesNotice(orderId: 2015)),
        lang,
      );
      expect(find.text('subs_notice'.tr), findsOneWidget);
      expect('subs_notice'.tr, isNot('subs_notice'));
      expect(find.text('subs_review'.tr), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('nothing waiting: hidden, then appears on the next look', (
    tester,
  ) async {
    final orders = _Orders({
      'amount_due': 0,
      'substitutions': [
        {'id': 1, 'status': 'accepted'},
      ],
    });
    Get.put<OrderRepository>(orders);
    await _pump(
      tester,
      const Scaffold(body: PendingChangesNotice(orderId: 2015)),
      'en',
    );
    expect(find.byType(ElevatedButton), findsNothing);

    orders.answer = {
      'substitutions': [
        {'id': 2, 'status': 'pending'},
      ],
    };
    await tester.pump(PendingChangesNotice.refreshEvery);
    await tester.pump();
    expect(find.byType(ElevatedButton), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cancelled cash booking mentions no refund', (tester) async {
    await _pump(tester, const BookingCancelledSuccessScreen(refunded: 0), 'en');
    expect(find.textContaining('cancelled successfully'), findsOneWidget);
    expect(find.textContaining('refunded'), findsNothing);
  });

  testWidgets('a paid booking says how much came back', (tester) async {
    await _pump(
      tester,
      const BookingCancelledSuccessScreen(refunded: 180),
      'en',
    );
    expect(
      find.textContaining('180 MRU has been refunded to your SAIMPEX Wallet'),
      findsOneWidget,
    );
  });
}
