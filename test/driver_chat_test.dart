// Chat with the order's driver: sending, the closed chat, refreshes, the
// background, and the button on the driver card.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/core/network/api_exception.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/l10n/app_locale.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/models/driver_chat_repository.dart';
import 'package:saimpex_v2/models/order_tracking.dart';
import 'package:saimpex_v2/views/driver_chat_screen.dart';
import 'package:saimpex_v2/views/widgets/tracking_widgets.dart';
import 'package:saimpex_v2/widgets/chat_driver_button.dart';

Map<String, dynamic> _msg(int id, String from, String text) => {
  'id': id,
  'from': from,
  'text': text,
  'image_url': null,
  'read': false,
  'at': '2026-12-30T10:05:00+00:00',
};

class _FakeRepo extends DriverChatRepository {
  _FakeRepo() : super(DioClient(SessionStore()));

  List<Map<String, dynamic>> messages = [_msg(1, 'driver', 'I am outside')];
  bool canSend = true;
  int loads = 0;
  Object? sendError;
  Completer<Map<String, dynamic>>? slowLoad;

  @override
  Future<Map<String, dynamic>> thread(int orderId, String language) {
    loads++;
    final slow = slowLoad;
    if (slow != null) return slow.future;
    return Future.value(_thread());
  }

  Map<String, dynamic> _thread() => {
    'messages': [...messages],
    'with_name': 'Sidi',
    'order_code': 'ORD-1',
    'can_send': canSend,
  };

  @override
  Future<Map<String, dynamic>?> send(
    int orderId,
    String language, {
    String? text,
    String? imagePath,
  }) async {
    if (sendError != null) throw sendError!;
    final sent = _msg(messages.length + 1, 'customer', text ?? '');
    messages = [...messages, sent];
    return sent;
  }
}

Future<void> _setLang(String code) async {
  SharedPreferences.setMockInitialValues({'app_language': code});
  await AppLocale.load();
}

Widget _app(Widget home) => GetMaterialApp(
  translations: AppTranslations(),
  locale: AppLocale.locale,
  fallbackLocale: AppLocale.fallbackLocale,
  supportedLocales: AppLocale.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: home,
);

void main() {
  late _FakeRepo repo;

  setUp(() async {
    await _setLang('en');
    repo = _FakeRepo();
    Get.put<DriverChatRepository>(repo);
  });
  tearDown(Get.reset);

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(_app(const DriverChatScreen(orderId: 7)));
    await tester.pump();
    await tester.pump();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump();
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('shows the thread in Mauritania time and sends a text', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Sidi'), findsOneWidget);
    expect(find.text('I am outside'), findsOneWidget);
    expect(find.text('10:05'), findsOneWidget);

    await type(tester, 'Coming down');
    expect(find.text('Coming down'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await close(tester);
  });

  testWidgets('a refresh that started before a send does not hide the message', (
    tester,
  ) async {
    await open(tester);
    final old = repo._thread();
    repo.slowLoad = Completer();
    await tester.pump(const Duration(seconds: 5));
    await type(tester, 'Coming down');
    repo.slowLoad!.complete(old);
    repo.slowLoad = null;
    await tester.pump();
    await tester.pump();
    expect(find.text('Coming down'), findsOneWidget);
    await close(tester);
  });

  testWidgets('order finished while writing: the chat closes, text is kept out', (
    tester,
  ) async {
    await open(tester);
    repo
      ..canSend = false
      ..sendError = const ApiException('This chat is closed');
    await type(tester, 'Hello?');
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(
      find.text('This chat is closed: the order is finished.'),
      findsOneWidget,
    );
    expect(find.text('I am outside'), findsOneWidget);
    // The error toast leaves first.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));
    await close(tester);
  });

  testWidgets('a finished order without messages does not invite writing', (
    tester,
  ) async {
    repo
      ..messages = []
      ..canSend = false;
    await open(tester);
    expect(find.text('No messages in this chat.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await close(tester);
  });

  testWidgets('no refresh in the background, one on return', (tester) async {
    await open(tester);
    final before = repo.loads;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump(const Duration(seconds: 20));
    expect(repo.loads, before);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(repo.loads, before + 1);
    await close(tester);
  });

  testWidgets('a long thread opens at the newest message, oldest on top', (
    tester,
  ) async {
    repo.messages = [
      for (var i = 1; i <= 40; i++) _msg(i, 'driver', 'Message $i'),
    ];
    await open(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Message 40').hitTestable(), findsOneWidget);
    expect(find.text('Message 1').hitTestable(), findsNothing);
    expect(
      tester.getTopLeft(find.text('Message 39')).dy,
      lessThan(tester.getTopLeft(find.text('Message 40')).dy),
    );
    await close(tester);
  });

  testWidgets('a push reloads only the open chat', (tester) async {
    expect(DriverChatScreen.refreshIfOpen(7), isFalse);
    await open(tester);
    repo.messages = [...repo.messages, _msg(2, 'driver', 'Blue gate?')];
    expect(DriverChatScreen.refreshIfOpen(8), isFalse);
    expect(DriverChatScreen.refreshIfOpen(7), isTrue);
    await tester.pump();
    await tester.pump();
    expect(find.text('Blue gate?'), findsOneWidget);
    await close(tester);
    expect(DriverChatScreen.refreshIfOpen(7), isFalse);
  });

  for (final lang in ['en', 'fr', 'ar']) {
    testWidgets('driver card shows Chat and Call on a small phone ($lang)', (
      tester,
    ) async {
      await _setLang(lang);
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final order = OrderTracking.fromJson({
        'order_id': 7,
        'status': 5,
        'driver': {'id': 3, 'name': 'Mohamed Lemine Ould Cheikh'},
      });
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) =>
                Scaffold(body: TrackingSummary.driverCard(context, order)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ChatDriverButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
