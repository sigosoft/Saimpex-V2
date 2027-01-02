import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/courier_repository.dart';
import 'package:saimpex_v2/utils/store_labels.dart';
import 'package:saimpex_v2/views/courier/courier_screen.dart';
import 'package:saimpex_v2/views/express/express_stores.dart';
import 'package:saimpex_v2/views/widgets/banner_status_bar.dart';
import 'package:saimpex_v2/views/widgets/min_order_row.dart';
import 'package:saimpex_v2/views/widgets/rating_offer_badges.dart';
import 'package:saimpex_v2/widgets/app_back_button.dart';

CourierCity city(int id, {double? lat, double? lng, double? km}) => CourierCity(
  id: id,
  englishName: '$id',
  frenchName: '$id',
  arabicName: '$id',
  latitude: lat,
  longitude: lng,
  serviceRadiusKm: km,
);

/// Customer app checklist, 2 Jan 2027 (LP-3890).
void main() {
  setUp(() {
    Get.testMode = true;
    Get.addTranslations(AppTranslations().keys);
    Get.locale = const Locale('en', 'US');
  });

  group('courier city follows the pickup', () {
    final nouakchott = city(1, lat: 18.0597, lng: -15.9562, km: 8);
    final atar = city(25);
    final rosso = city(26, lat: 16.5138, lng: -15.805);
    final all = [atar, nouakchott, rosso];
    test('a city whose area has the point wins', () {
      expect(courierCityOf(all, atar, 18.0856, -15.9785)?.id, 1);
    });
    test('kept when its own area has the point', () {
      expect(courierCityOf(all, nouakchott, 18.06, -15.95)?.id, 1);
    });
    test('a city without coordinates is kept when no area has the point', () {
      expect(courierCityOf(all, atar, 20.5, -13.0)?.id, 25);
    });
    test('without areas the nearest city wins', () {
      final near = city(2, lat: 18.06, lng: -15.95);
      expect(courierCityOf([rosso, near], rosso, 18.08, -15.97)?.id, 2);
    });
  });

  test('booking status and place in the app language', () {
    expect(bookingStatusLabel(3, 'In Progress'), 'In progress');
    Get.locale = const Locale('ar', 'SA');
    expect(bookingStatusLabel(10, 'Cancelled'), 'core_status_10'.tr);
    expect(bookingStatusLabel(2, 'Waiting for Pickup'), 'بانتظار الاستلام');
    expect(bookingStatusLabel(5, 'Something new'), 'Something new');
    expect(bookingPlaceLabel('At Home'), 'في المنزل');
    expect(bookingPlaceLabel('12 Main Street'), '12 Main Street');
  });

  test('an Arabic date is one right-to-left piece', () {
    Get.locale = const Locale('ar', 'SA');
    final text = readableDateTime('2026-11-02 12:22:12');
    expect(text.runes.first, 0x2067);
    expect(text.runes.last, 0x2069);
    expect(text.contains(String.fromCharCode(0x200E)), isFalse);
  });

  test('express card: the cart fee, else the old price', () {
    String fee(Map<String, dynamic> row) =>
        ExpressStores.card(row, 'Food')['points']!;
    expect(
      fee({'delivery_fee': 50, 'delivery_price': '100'}),
      'Delivery 50 MRU',
    );
    expect(
      fee({'delivery_fee': 0, 'free_delivery': true, 'delivery_price': '100'}),
      'core_free_delivery'.tr,
    );
    expect(fee({'delivery_price': '100'}), 'Delivery 100 MRU');
  });

  testWidgets('no star without a rating', (tester) async {
    Widget badges(String rating) => MaterialApp(
      home: RatingOfferBadges(rating: rating, discount: ''),
    );
    await tester.pumpWidget(badges(''));
    expect(find.byIcon(Icons.star_rounded), findsNothing);
    await tester.pumpWidget(badges('4.5'));
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
  });

  testWidgets('minimum order row', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MinOrderRow(0)));
    expect(find.byType(Icon), findsNothing);
    await tester.pumpWidget(const MaterialApp(home: MinOrderRow('100.00')));
    expect(find.textContaining('100'), findsOneWidget);
  });

  testWidgets('the back button is not stretched by an app bar', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(width: 54, height: 56, child: AppBackButton()),
        ),
      ),
    );
    expect(tester.getSize(find.byType(Container)), const Size(38, 38));
  });

  testWidgets('status bar icons turn dark past the banner', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BannerStatusBar(
          child: SingleChildScrollView(child: SizedBox(height: 3000)),
        ),
      ),
    );
    Brightness? icons() => tester
        .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byType(AnnotatedRegion<SystemUiOverlayStyle>).last,
        )
        .value
        .statusBarIconBrightness;
    expect(icons(), Brightness.light);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -400),
    );
    await tester.pump();
    expect(icons(), Brightness.dark);
  });
}
