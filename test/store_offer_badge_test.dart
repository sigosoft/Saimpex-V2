// BUG-057: a store's offer is the biggest discount among its items, so its
// badge says "Up to 14% OFF"; an item's own discount stays "14% OFF". The
// repositories run on a fake server; the badges are measured on narrow cards.

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/controllers/home_controller.dart';
import 'package:saimpex_v2/core/network/api_constants.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/food_repository.dart';
import 'package:saimpex_v2/models/general_repository.dart';
import 'package:saimpex_v2/models/grocery_repository.dart';
import 'package:saimpex_v2/models/pharmacy_repository.dart';
import 'package:saimpex_v2/models/water_repository.dart';
import 'package:saimpex_v2/utils/store_labels.dart';
import 'package:saimpex_v2/views/grocery/grocery_screen.dart';
import 'package:saimpex_v2/views/my_favourites_screen.dart';
import 'package:saimpex_v2/views/water/water_nearby_suppliers_screen.dart';
import 'package:saimpex_v2/views/water/water_supplier_details_screen.dart';
import 'package:saimpex_v2/views/widgets/rating_offer_badges.dart';

const _store = {
  'en': 'Up to 14% OFF',
  'fr': "Jusqu'à -14 %",
  'ar': 'خصم حتى 14%',
};
const _item = {'en': '14% OFF', 'fr': '-14 %', 'ar': 'خصم 14%'};

/// Every request gets [data]; water/plans gets [plans].
DioClient _server(Object data, {List<Map<String, dynamic>>? plans}) {
  final client = DioClient(Get.find<SessionStore>());
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'status': true,
            'data': plans != null && options.path == ApiConstants.waterPlans
                ? plans
                : data,
            'message': {
              'message_en': ['Done'],
            },
          },
        ),
        true,
      ),
    ),
  );
  return client;
}

Future<void> _open(
  WidgetTester tester,
  String language,
  Widget home, {
  Size size = const Size(320, 700),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: Locale(language),
      supportedLocales: const [Locale('en'), Locale('fr'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The badge is one line, inside [card], and apart from [others].
void _expectFits(
  WidgetTester tester,
  Finder badge,
  Rect card, [
  List<Rect> others = const [],
]) {
  final rect = tester.getRect(badge);
  expect(rect.width, greaterThan(20));
  expect(rect.height, lessThan(26));
  expect(rect.left, greaterThanOrEqualTo(card.left));
  expect(rect.right, lessThanOrEqualTo(card.right));
  for (final other in others) {
    expect(rect.overlaps(other), isFalse, reason: '$rect over $other');
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final session = SessionStore();
    await session.init();
    Get.put<SessionStore>(session);
    Get.addTranslations(AppTranslations().keys);
  });

  tearDown(Get.reset);

  for (final lang in ['en', 'fr', 'ar']) {
    group(lang, () {
      setUp(() => Get.locale = Locale(lang));

      test('labels', () {
        expect(storeOffLabel(14), _store[lang]);
        expect(offLabel(14), _item[lang]);
        // The API's text, and favourites saved in any language, old or new.
        for (final saved in [..._store.values, ..._item.values]) {
          expect(localizedStoreText(saved), _store[lang], reason: saved);
        }
        expect(localizedStoreText('Buy 1 get 1'), 'Buy 1 get 1');
        expect(localizedStoreText('50 MRU off'), '50 MRU off');
        expect(localizedStoreText(''), '');
      });

      test('food', () async {
        final rows = [
          {'id': 1, 'offer_percentage': 14},
          {'id': 2, 'offer_text': '14% OFF'},
        ];
        final home = await FoodRepository(
          _server({'restaurants': rows, 'trending': rows}),
        ).fetchRestaurantHomeV2(latitude: 1, longitude: 1, language: lang);
        final cards = [...home.restaurants, ...home.trending];
        expect(cards, isNotEmpty);
        expect(cards.map((c) => c['discount']).toSet(), {_store[lang]});

        for (final row in rows) {
          final page = await FoodRepository(_server(row))
              .fetchRestaurantDetails(
                restaurantId: 1,
                latitude: 1,
                longitude: 1,
                language: lang,
              );
          expect(page['discount'], _store[lang]);
        }

        final items =
            await FoodRepository(
              _server({
                'items': [
                  {'menu_id': 1, 'price': 100, 'discount_price': 86},
                  {'menu_id': 2, 'price': 100, 'offer_percentage': 14},
                  {'menu_id': 3, 'price': 100},
                ],
              }),
            ).fetchRestaurantItems(
              restaurantId: 1,
              categoryId: 1,
              page: 1,
              language: lang,
            );
        expect(items.map((i) => i['discount']), [_item[lang], _item[lang], '']);
      });

      test('home', () async {
        final home = await GeneralRepository(
          _server({
            'trending': [
              {'id': 1, 'offer_text': '14% OFF'},
              {'id': 2, 'offer_percentage': 14},
              {'id': 3, 'max_offer_percentage': 14},
              {'id': 4},
            ],
          }),
        ).fetchHome(latitude: 1, longitude: 1, language: lang);
        expect((home['trending'] as List).map((c) => c['discount']), [
          _store[lang],
          _store[lang],
          _store[lang],
          '',
        ]);
      });

      test('grocery', () async {
        final repo = GroceryRepository(
          _server({
            'top_stores': [
              {'id': 1, 'offer_text': '14% OFF'},
              {'id': 2, 'offer_percentage': 14},
              {'id': 3, 'max_offer_percentage': 14},
              {'id': 4},
            ],
            'offer_percentage': 14,
            'items': [
              {'menu_id': 1, 'price': 100, 'offer_percentage': 14},
            ],
          }),
        );
        final home = await repo.fetchGroceryHomeV2(
          latitude: 1,
          longitude: 1,
          language: lang,
        );
        expect(home.topStores.map((c) => c['discount']), [
          _store[lang],
          _store[lang],
          _store[lang],
          '',
        ]);
        final page = await repo.fetchGroceryDetails(
          groceryId: 1,
          latitude: 1,
          longitude: 1,
          language: lang,
        );
        expect(page['discount'], _store[lang]);
        final items = await repo.fetchGroceryItems(
          groceryId: 1,
          language: lang,
        );
        expect(items.single['discount'], _item[lang]);
      });

      test('pharmacy', () async {
        final repo = PharmacyRepository(
          _server({
            'pharmacy': {'pharmacy_id': 1, 'offer_percentage': '14.00'},
            'pharmacies': [
              {'pharmacy_id': 1, 'offer_text': '14% OFF'},
            ],
            'items': {
              'data': [
                {'menu_id': 1, 'offer_percentage': 14},
              ],
            },
          }),
        );
        final store = await repo.fetchStore(
          pharmacyId: 1,
          latitude: 1,
          longitude: 1,
          language: lang,
        );
        expect(store.pharmacy['discount'], _store[lang]);
        expect(store.items.single['discount'], _item[lang]);
        final found = await repo.searchPharmaciesV2(
          latitude: 1,
          longitude: 1,
          language: lang,
        );
        expect(found.pharmacies.single['discount'], _store[lang]);
      });

      test('water', () async {
        final home = await WaterRepository(
          _server({
            'nearby_suppliers': [
              {'id': 1, 'offer_percentage': 14},
              {'id': 2, 'offer_percentage': 0},
            ],
          }),
        ).fetchHome(latitude: 1, longitude: 1, language: lang);
        expect(home.nearbySuppliers.map((c) => c['discount']), [
          _store[lang],
          '',
        ]);
        // One answer serves both requests: categories, then their items.
        final items = await WaterRepository(
          _server({
            'data': [
              {'category_id': 1, 'menu_id': 1, 'offer_percentage': 14},
            ],
          }),
        ).fetchSupplierProducts(waterVendorId: 1, language: lang);
        expect(items.map((i) => i['discount']), everyElement(_item[lang]));
      });

      for (final width in [190.0, 220.0]) {
        testWidgets('fits a $width card beside the heart', (tester) async {
          const card = Key('card'), heart = Key('heart');
          await _open(
            tester,
            lang,
            Center(
              child: SizedBox(
                key: card,
                width: width,
                height: 120,
                child: Stack(
                  children: [
                    PositionedDirectional(
                      top: 10,
                      start: 10,
                      end: 42,
                      child: RatingOfferBadges(
                        rating: '4.5',
                        discount: _store[lang]!,
                      ),
                    ),
                    const PositionedDirectional(
                      top: 8,
                      end: 8,
                      child: SizedBox(key: heart, width: 26, height: 26),
                    ),
                  ],
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          final star = tester.getRect(find.byIcon(Icons.star_rounded));
          final badge = find.text(_store[lang]!);
          _expectFits(tester, badge, tester.getRect(find.byKey(card)), [
            tester.getRect(find.byKey(heart)),
            tester.getRect(find.text('4.5')),
          ]);
          // The rating comes first: on the right in Arabic.
          final left = tester.getRect(badge).left;
          expect(lang == 'ar' ? left < star.left : left > star.left, isTrue);
        });
      }

      testWidgets('My Favourites: a card saved with the old text', (
        tester,
      ) async {
        final home = Get.put(HomeController());
        home.favourites.add({
          'id': '1',
          'title': 'Bakery Nour',
          'rating': '4.5',
          'discount': '14% OFF',
        });
        await _open(tester, lang, const MyFavouritesScreen());
        final heart = find.ancestor(
          of: find.byIcon(Icons.favorite_rounded),
          matching: find.byType(Container),
        );
        _expectFits(
          tester,
          find.text(_store[lang]!),
          const Rect.fromLTWH(16, 0, 288, 700),
          [tester.getRect(heart.first)],
        );
      });

      testWidgets('Grocery cards: the rating is beside the offer', (
        tester,
      ) async {
        Get.put(HomeController());
        Get.put(
          GroceryRepository(
            _server({
              'top_stores': [
                {
                  'id': 1,
                  'name': 'Nour',
                  'rating': 4.5,
                  'offer_percentage': 14,
                },
              ],
              'delivery_15_minutes': [
                {
                  'id': 1,
                  'name': 'Nour',
                  'rating': 4.5,
                  'offer_percentage': 14,
                },
              ],
            }),
          ),
        );
        await _open(
          tester,
          lang,
          const GroceryScreen(),
          // Wide: the test font is about twice as wide as the app's.
          size: const Size(800, 3000),
        );
        final badges = find.byType(StoreOfferBadge);
        expect(badges, findsNWidgets(2));
        for (var i = 0; i < 2; i++) {
          final row = find
              .ancestor(of: badges.at(i), matching: find.byType(Row))
              .first;
          final stack = find
              .ancestor(of: badges.at(i), matching: find.byType(Stack))
              .first;
          expect(tester.getSize(stack).width, 240);
          _expectFits(tester, badges.at(i), tester.getRect(stack), [
            tester.getRect(
              find.descendant(of: row, matching: find.text('4.5')),
            ),
            tester.getRect(
              find.descendant(
                of: stack,
                matching: find.byIcon(Icons.favorite_border_rounded),
              ),
            ),
          ]);
        }
      });

      testWidgets('water supplier card', (tester) async {
        Get.put(HomeController());
        Get.put(
          WaterRepository(
            _server(
              {
                'nearby_suppliers': [
                  {'id': 1, 'rating': 4.5, 'offer_percentage': 14},
                ],
              },
              plans: [
                // Only suppliers with a plan are listed.
                {'id': 1, 'product_id': 7, 'product_name_en': 'Water'},
              ],
            ),
          ),
        );
        await _open(tester, lang, const WaterNearbySuppliersScreen());
        expect(tester.takeException(), isNull);
        final card = find.byType(StoreOfferBadge);
        expect(card, findsOneWidget);
        _expectFits(tester, card, const Rect.fromLTWH(16, 0, 288, 700), [
          tester.getRect(find.text('4.5')),
        ]);
      });

      testWidgets('water supplier page header', (tester) async {
        Get.put(HomeController());
        Get.put(WaterRepository(_server(<String, dynamic>{})));
        final supplier = {
          'id': '1',
          'name': 'Eau',
          'title': 'Eau',
          'subtitle': 'Ksar',
          'image': '',
          'rating': '4.5',
          'time': '30-45 min',
          'dist': '12.3 Km',
          'discount': _store[lang]!,
        };
        await _open(
          tester,
          lang,
          WaterSupplierDetailsScreen(supplier: supplier),
          // The test font is about twice as wide as the app's.
          textScale: 0.55,
        );
        // The French chat button below overflows here (not this badge); only the
        // badge's row is checked here.
        tester.takeException();
        final header = find.byType(StoreOfferBadge);
        expect(header, findsOneWidget);
        _expectFits(
          tester,
          header,
          tester.getRect(
            find.ancestor(of: header, matching: find.byType(Row)).first,
          ),
          [tester.getRect(find.text('12.3 Km'))],
        );
      });
    });
  }
}
