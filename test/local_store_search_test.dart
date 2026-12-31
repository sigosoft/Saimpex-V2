// Local Stores search box: camera and mic as in Figma (no filter button), and
// the spoken words filter the stores like typed ones. The mic is the real
// widget on top of a fake speech channel.

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/core/network/api_constants.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/grocery_repository.dart';
import 'package:saimpex_v2/models/wallet_repository.dart';
import 'package:saimpex_v2/views/local_store/local_store_screen.dart';
import 'package:saimpex_v2/views/rewards_referral_screen.dart';
import 'package:saimpex_v2/views/wallet_screen.dart';
import 'package:saimpex_v2/views/widgets/mic_button.dart';
import 'package:saimpex_v2/views/widgets/search_camera_button.dart';
import 'package:saimpex_v2/views/widgets/search_mic_button.dart';
import 'package:saimpex_v2/widgets/see_all_button.dart';

const _speech = MethodChannel('plugin.csdcorp.com/speech_to_text');

/// What the app asked the phone's speech service.
final _speechCalls = <String>[];

/// The phone heard [words]; [isFinal] when the phrase is over.
Future<void> _hear(
  WidgetTester tester,
  String words, {
  bool isFinal = false,
}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    _speech.name,
    _speech.codec.encodeMethodCall(
      MethodCall(
        'textRecognition',
        jsonEncode({
          'alternates': [
            {'recognizedWords': words, 'confidence': 0.9},
          ],
          'resultType': isFinal ? 2 : 0,
        }),
      ),
    ),
    (_) {},
  );
  await _settle(tester);
}

Map<String, dynamic> _store(int id, String name, String category) => {
  'id': id,
  'name': name,
  'category': category,
  'rating': '4.5',
};

void _useServer({List<Map<String, dynamic>>? stores}) {
  final client = DioClient(Get.find<SessionStore>());
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) => handler.resolve(
        Response(
          requestOptions: options,
          statusCode: 200,
          data: {
            'status': true,
            'data': options.path == ApiConstants.localStoreHome
                ? {
                    'stores':
                        stores ??
                        [
                          _store(1, 'Bakery Nour', 'Bread'),
                          _store(2, 'Atlas Shoes', 'Fashion'),
                          _store(3, 'City Phones', 'Electronics'),
                          _store(4, 'Oasis Books', 'Books'),
                        ],
                  }
                : <String, dynamic>{},
            'message': {
              'message_en': ['Done'],
            },
          },
        ),
        true,
      ),
    ),
  );
  Get.put<GroceryRepository>(
    GroceryRepository.localStore(client),
    tag: GroceryRepository.localStoreTag,
  );
  Get.put<WalletRepository>(WalletRepository(client));
}

/// Not pumpAndSettle: the mic pulses for as long as it listens.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _open(
  WidgetTester tester, {
  String language = 'en',
  // Wide: the test font is about twice as wide as the app's.
  Size size = const Size(700, 2400),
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
      home: const LocalStoreScreen(),
    ),
  );
  await _settle(tester);
}

bool _listening(WidgetTester tester) =>
    tester.widget<MicButton>(find.byType(MicButton)).listening;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final session = SessionStore();
    await session.init();
    session.isLoggedIn.value = true;
    Get.put<SessionStore>(session);
    _speechCalls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_speech, (call) async {
          _speechCalls.add(call.method);
          return true;
        });
  });

  tearDown(Get.reset);

  testWidgets('camera and mic, no QR icon and no filter button', (
    tester,
  ) async {
    _useServer();
    await _open(tester);

    expect(find.byIcon(Icons.tune_rounded), findsNothing);
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsNothing);
    expect(find.byType(SearchMicButton), findsOneWidget);
    final picture = tester.widget<Image>(
      find.descendant(
        of: find.byType(SearchCameraButton),
        matching: find.byType(Image),
      ),
    );
    expect(
      (picture.image as AssetImage).assetName,
      'lib/assets/images/Camera.png',
    );
  });

  testWidgets('spoken words filter the stores while they come', (tester) async {
    _useServer();
    await _open(tester);
    expect(find.text('Atlas Shoes'), findsWidgets);

    await tester.tap(find.byType(SearchMicButton));
    await _settle(tester);
    expect(_speechCalls, contains('listen'));
    expect(_listening(tester), isTrue);

    await _hear(tester, 'bakery'); // Not final yet.
    expect(find.text('Bakery Nour'), findsWidgets);
    expect(find.text('Atlas Shoes'), findsNothing);

    await _hear(tester, 'fashion', isFinal: true); // By category.
    expect(find.text('Atlas Shoes'), findsWidgets);
    expect(find.text('Bakery Nour'), findsNothing);
    expect(_listening(tester), isFalse);

    // Typing still filters, and an empty box shows every store again.
    await tester.enterText(find.byType(TextField), 'phones');
    await tester.pump();
    expect(find.text('City Phones'), findsWidgets);
    expect(find.text('Atlas Shoes'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('Bakery Nour'), findsWidgets);
    expect(find.text('Atlas Shoes'), findsWidgets);
  });

  testWidgets('the pinned mic keeps listening when the list gets shorter', (
    tester,
  ) async {
    _useServer(
      stores: [
        _store(1, 'Bakery Nour', 'Bread'),
        for (var i = 2; i < 12; i++) _store(i, 'Atlas Shoes $i', 'Fashion'),
      ],
    );
    await _open(tester, size: const Size(700, 1000));
    final searchBox = find.byType(TextField);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -1500),
    );
    await _settle(tester);
    expect(tester.getTopLeft(searchBox).dy, lessThan(60)); // Pinned.

    await tester.tap(find.byType(SearchMicButton));
    await _settle(tester);
    _speechCalls.clear();
    await _hear(tester, 'nothing like this');
    await _settle(tester);
    // The short page scrolled back: the bar is in its place again.
    expect(tester.getTopLeft(searchBox).dy, greaterThan(60));
    expect(_speechCalls, isNot(contains('cancel')));
    expect(_listening(tester), isTrue);

    await _hear(tester, 'bakery', isFinal: true);
    expect(find.text('Bakery Nour'), findsWidgets);
    expect(find.text('Atlas Shoes 2'), findsNothing);
  });

  testWidgets('typing in the pinned box keeps the keyboard open', (
    tester,
  ) async {
    _useServer(
      stores: [
        for (var i = 1; i < 12; i++) _store(i, 'Atlas Shoes $i', 'Fashion'),
      ],
    );
    await _open(tester, size: const Size(700, 1000));
    final searchBox = find.byType(TextField);
    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -1500),
    );
    await _settle(tester);
    expect(tester.getTopLeft(searchBox).dy, lessThan(60)); // Pinned.

    await tester.enterText(searchBox, 'nothing like this');
    await _settle(tester);
    expect(tester.getTopLeft(searchBox).dy, greaterThan(60));
    final field = tester.state<EditableTextState>(find.byType(EditableText));
    expect(field.widget.focusNode.hasFocus, isTrue);
  });

  testWidgets('a search with no match says so', (tester) async {
    _useServer();
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No results for "zzz"'), findsOneWidget);
    expect(find.text('st_no_local_stores'.tr), findsNothing);
  });

  testWidgets('no stores near the address keeps its own message', (
    tester,
  ) async {
    _useServer(stores: []);
    await _open(tester);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('st_no_local_stores'.tr), findsOneWidget);
  });

  testWidgets('Arabic: search, text, camera, mic from right to left', (
    tester,
  ) async {
    _useServer();
    await _open(tester, language: 'ar', size: const Size(700, 2400));
    final box = find.byType(TextField);
    expect(Directionality.of(tester.element(box)), TextDirection.rtl);
    final search = tester.getCenter(find.byIcon(Icons.search_rounded)).dx;
    final text = tester.getCenter(box).dx;
    final camera = tester.getCenter(find.byType(SearchCameraButton)).dx;
    final mic = tester.getCenter(find.byType(SearchMicButton)).dx;
    expect([
      search,
      text,
      camera,
      mic,
    ], [search, text, camera, mic]..sort((a, b) => b.compareTo(a)));
    expect(find.text('ماذا تحتاج اليوم؟'), findsOneWidget);

    await tester.tap(find.byType(SearchMicButton));
    await _settle(tester);
    await _hear(tester, 'bakery', isFinal: true);
    expect(find.text('Atlas Shoes'), findsNothing);
  });

  for (final (name, button) in [
    ('"Shop Local Now" on the banner', find.byType(PageView)),
    ('See All', find.byType(SeeAllButton)),
  ]) {
    testWidgets('$name goes to the full list, below the pinned search', (
      tester,
    ) async {
      _useServer(
        stores: [
          for (var i = 1; i < 12; i++) _store(i, 'Atlas Shoes $i', 'Fashion'),
        ],
      );
      await _open(tester, size: const Size(700, 1000));
      final header = find.text('st_browse_all_stores'.tr);
      await tester.tap(button);
      await _settle(tester);
      final bar = tester.getRect(
        find
            .ancestor(
              of: find.byType(TextField),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(bar.top, 0); // Pinned.
      expect(
        tester.getTopLeft(header).dy,
        inInclusiveRange(bar.bottom, bar.bottom + 30),
      );
    });
  }

  Finder walletChip() => find.byWidgetPredicate(
    (widget) =>
        widget is Image &&
        widget.image is AssetImage &&
        (widget.image as AssetImage).assetName ==
            'lib/assets/images/wallet_home.png',
  );

  testWidgets('the wallet chip opens the wallet, not Rewards', (tester) async {
    _useServer();
    await _open(tester);
    await tester.tap(walletChip());
    await _settle(tester);
    expect(find.byType(WalletScreen), findsOneWidget);
    expect(find.byType(RewardsReferralScreen), findsNothing);
  });

  testWidgets('a guest is asked to log in before the wallet', (tester) async {
    Get.find<SessionStore>().isLoggedIn.value = false;
    _useServer();
    await _open(tester);
    await tester.tap(walletChip());
    await _settle(tester);
    expect(find.byType(WalletScreen), findsNothing);
    expect(find.text('ease_login_title'.tr), findsOneWidget);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
