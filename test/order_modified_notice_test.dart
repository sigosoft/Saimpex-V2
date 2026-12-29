// FIN-06: the "Order updated" notice and history on an order Admin edited.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/l10n/app_locale.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/views/widgets/order_modified_notice.dart';

Map<String, dynamic> _edited(List<Map<String, dynamic>> mods) => {
  'is_modified': mods.isNotEmpty,
  'modifications': mods,
};

const _edit1 = {
  'at': '28 Dec 2026 02:10 PM',
  'at_iso': '2026-12-28T14:10:00+00:00',
  'remark': 'Removed the Fanta (out of stock).',
};
const _edit2 = {
  'at': '28 Dec 2026 04:30 PM',
  'at_iso': '2026-12-28T16:30:00+00:00',
  'remark': 'Order edited by admin',
};

Future<void> _pump(
  WidgetTester tester,
  Map<String, dynamic> detail,
  String lang,
) async {
  SharedPreferences.setMockInitialValues({'app_language': lang});
  await AppLocale.load();
  Get.clearTranslations();
  Get.addTranslations(AppTranslations().keys);
  Get.locale = AppLocale.locale;
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: AppLocale.locale,
      home: Scaffold(
        body: SingleChildScrollView(child: OrderModifiedNotice(detail: detail)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('OrderModification.listFrom', () {
    test('an order nobody edited, or a server without the keys, has none', () {
      expect(OrderModification.listFrom({}), isEmpty);
      expect(OrderModification.listFrom({'modifications': null}), isEmpty);
      expect(OrderModification.listFrom(_edited([])), isEmpty);
    });

    test(
      'keeps the order, the admin summary, and hides the default English text',
      () {
        final list = OrderModification.listFrom(_edited([_edit1, _edit2]));
        expect(list, hasLength(2));
        expect(list.first.remark, 'Removed the Fanta (out of stock).');
        expect(list.last.remark, isEmpty);
      },
    );

    test('a bad time keeps the entry without a time', () {
      final list = OrderModification.listFrom(
        _edited([
          {'at_iso': 'soon', 'remark': 'x'},
        ]),
      );
      expect(list.single.time, isNull);
      expect(list.single.timeText, isEmpty);
    });
  });

  group('OrderModifiedNotice', () {
    testWidgets('shows nothing for an order nobody edited', (tester) async {
      await _pump(tester, {'is_modified': false, 'modifications': []}, 'en');
      expect(find.text('Order updated'), findsNothing);
      await _pump(tester, {}, 'en');
      expect(find.text('Order updated'), findsNothing);
    });

    testWidgets('edited order: marker, then the history on tap', (
      tester,
    ) async {
      await _pump(tester, _edited([_edit1, _edit2]), 'en');
      expect(find.text('Order updated'), findsOneWidget);
      expect(
        find.textContaining('SAIMPEX changed this order on'),
        findsOneWidget,
      );
      expect(find.text('Removed the Fanta (out of stock).'), findsNothing);

      await tester.tap(find.text('View changes'));
      await tester.pump();
      expect(find.text('Removed the Fanta (out of stock).'), findsOneWidget);
      // The default summary is shown translated, not as the server's English text.
      expect(find.text('The items or prices were updated.'), findsOneWidget);
      expect(find.text('Order edited by admin'), findsNothing);
      expect(find.text('Hide changes'), findsOneWidget);
    });

    testWidgets('French and Arabic', (tester) async {
      await _pump(tester, _edited([_edit1]), 'fr');
      expect(find.text('Commande modifiée'), findsOneWidget);
      expect(find.text('Voir les modifications'), findsOneWidget);
      await _pump(tester, _edited([_edit1]), 'ar');
      expect(find.text('تم تعديل الطلب'), findsOneWidget);
      expect(find.text('عرض التعديلات'), findsOneWidget);
    });

    testWidgets('is_modified without a list still shows the marker', (
      tester,
    ) async {
      await _pump(tester, {'is_modified': true}, 'en');
      expect(find.text('Order updated'), findsOneWidget);
      expect(find.text('View changes'), findsNothing);
    });
  });
}
