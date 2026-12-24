// Batch trip: the tracking message while the driver delivers another order
// first, and the PIN card that names its order.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/l10n/app_locale.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/order_tracking.dart';
import 'package:saimpex_v2/views/widgets/tracking_widgets.dart';

/// Sets the app language without Get.updateLocale (not allowed outside a
/// widget test's frame).
Future<void> _setLang(String code) async {
  SharedPreferences.setMockInitialValues({'app_language': code});
  await AppLocale.load();
}

OrderTracking _track(Map<String, dynamic> data) => OrderTracking.fromJson(data);

Map<String, dynamic> _batch(int stops) => {
  'batch_delivery': {
    'stops_before_you': stops,
    'message_en': stops > 0
        ? 'The driver is making another delivery first.'
        : null,
    'message_fr': stops > 0
        ? "Le livreur effectue d'abord une autre livraison."
        : null,
    'message_ar': stops > 0 ? 'السائق يقوم بتوصيل طلب آخر أولاً.' : null,
  },
};

void main() {
  test('normal order: batch_delivery null shows nothing', () {
    expect(_track({'batch_delivery': null}).batchMessage, isEmpty);
    expect(_track({}).batchMessage, isEmpty);
  });

  test('no stop before this one: messages are null, show nothing', () {
    expect(_track(_batch(0)).batchMessage, isEmpty);
  });

  test('another delivery first: the message for the app language', () async {
    await _setLang('en');
    expect(
      _track(_batch(1)).batchMessage,
      'The driver is making another delivery first.',
    );
    await _setLang('fr');
    expect(
      _track(_batch(1)).batchMessage,
      "Le livreur effectue d'abord une autre livraison.",
    );
    await _setLang('ar');
    expect(_track(_batch(2)).batchMessage, 'السائق يقوم بتوصيل طلب آخر أولاً.');
  });

  test('missing language falls back to English', () async {
    await _setLang('fr');
    final t = _track({
      'batch_delivery': {
        'stops_before_you': 1,
        'message_en': 'English only',
        'message_fr': null,
      },
    });
    expect(t.batchMessage, 'English only');
  });

  group('PIN card', () {
    Future<void> pump(WidgetTester tester, String lang, String code) async {
      await _setLang(lang);
      Get.clearTranslations();
      Get.addTranslations(AppTranslations().keys);
      Get.locale = AppLocale.locale;
      await tester.pumpWidget(
        GetMaterialApp(
          translations: AppTranslations(),
          locale: AppLocale.locale,
          home: Scaffold(
            body: TrackingSummary.pinCard('4821', orderCode: code),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('English: PIN for the order, with the hint', (tester) async {
      await pump(tester, 'en', 'ORD-001890');
      expect(find.text('PIN for ORD-001890'), findsOneWidget);
      expect(
        find.text('Give the driver the PIN of the order you are receiving.'),
        findsOneWidget,
      );
      expect(find.text('4821'), findsOneWidget);
    });

    testWidgets('French', (tester) async {
      await pump(tester, 'fr', 'ORD-001890');
      expect(find.text('Code pour ORD-001890'), findsOneWidget);
      expect(
        find.text('Donnez au livreur le code de la commande que vous recevez.'),
        findsOneWidget,
      );
    });

    testWidgets('Arabic', (tester) async {
      await pump(tester, 'ar', 'ORD-001890');
      expect(find.text('رمز الطلب \u2066ORD-001890\u2069'), findsOneWidget);
      expect(find.text('أعطِ السائق رمز الطلب الذي تستلمه.'), findsOneWidget);
    });

    testWidgets('no order number: the old card text', (tester) async {
      await pump(tester, 'en', '');
      expect(find.text('Delivery PIN'), findsOneWidget);
    });
  });
}
