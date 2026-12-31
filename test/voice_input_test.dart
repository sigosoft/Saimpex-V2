// Several mics in one app: the speech plugin is one shared object, so its
// status and errors must reach the mic that is listening now, not the first
// one used since the app opened. The mics are the real widgets on top of a
// fake speech channel that answers like the Android plugin.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/views/chatbot_ai_chat_screen.dart';
import 'package:saimpex_v2/views/widgets/home_search_box.dart';
import 'package:saimpex_v2/views/widgets/mic_button.dart';
import 'package:saimpex_v2/views/widgets/search_mic_button.dart';

const _speech = MethodChannel('plugin.csdcorp.com/speech_to_text');

/// The phone is recording.
bool _recording = false;

/// How many times the phone started recording.
int _listens = 0;

Future<void> _send(String method, String argument) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          _speech.name,
          _speech.codec.encodeMethodCall(MethodCall(method, argument)),
          (_) {},
        );

Future<void> _endRecording() async {
  _recording = false;
  await _send('notifyStatus', 'notListening');
  await _send('notifyStatus', 'doneNoResult');
}

Future<Object?> _phone(MethodCall call) async {
  switch (call.method) {
    case 'listen':
      if (_recording) return false;
      _recording = true;
      _listens++;
      await _send('notifyStatus', 'listening');
    case 'stop' || 'cancel':
      if (!_recording) return false;
      await _endRecording();
  }
  return true;
}

/// Not pumpAndSettle: a mic pulses for as long as it listens.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The phone heard nothing: it stops, then reports the error.
Future<void> _hearNothing(WidgetTester tester) async {
  await _endRecording();
  await _send(
    'notifyError',
    jsonEncode({'errorMsg': 'error_no_match', 'permanent': true}),
  );
  await _settle(tester);
}

Future<void> _show(WidgetTester tester, List<Widget> children) async {
  await tester.pumpWidget(
    GetMaterialApp(
      translations: AppTranslations(),
      locale: const Locale('en'),
      home: Scaffold(body: Column(children: children)),
    ),
  );
  await _settle(tester);
}

Widget _mic(String name) =>
    SearchMicButton(key: ValueKey(name), controller: TextEditingController());

Finder _find(String name) => find.byKey(ValueKey(name));

bool _looksRecording(WidgetTester tester, String name) => tester
    .widget<MicButton>(
      find.descendant(of: _find(name), matching: find.byType(MicButton)),
    )
    .listening;

final _homeMic = find.byWidgetPredicate(
  (widget) =>
      widget is Image &&
      widget.image is AssetImage &&
      (widget.image as AssetImage).assetName == 'lib/assets/images/Voice.png',
);

Finder get _homeBanner => find.text('core_home_search_recording'.tr);

Finder get _noMatchToast => find.text('core_home_search_no_match'.tr);

/// The toast lies over the bottom of the page for two seconds.
Future<void> _waitForToastToGo(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await _settle(tester);
  }
}

/// Lets the toast and the plugin's timers run out.
Future<void> _finish(WidgetTester tester) async {
  await _waitForToastToGo(tester);
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 25));
}

void main() {
  setUp(() {
    _recording = false;
    _listens = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_speech, _phone);
  });

  tearDown(Get.reset);

  testWidgets('a mic on a later page stops when it hears nothing', (
    tester,
  ) async {
    for (final page in ['first', 'second', 'third']) {
      await _show(tester, [_mic(page)]);
      await tester.tap(_find(page));
      await _settle(tester);
      expect(_looksRecording(tester, page), isTrue, reason: page);

      await _hearNothing(tester);
      expect(_looksRecording(tester, page), isFalse, reason: page);
      expect(_noMatchToast, findsOneWidget, reason: page);
    }
    expect(_listens, 3);
    await _finish(tester);
  });

  testWidgets('Home, another mic, then Home again: each one stops', (
    tester,
  ) async {
    await _show(tester, [const HomeSearchBox(), _mic('other')]);
    for (var round = 0; round < 2; round++) {
      await tester.tap(_homeMic);
      await _settle(tester);
      expect(_homeBanner, findsOneWidget);
      await _hearNothing(tester);
      expect(_homeBanner, findsNothing);
      expect(_noMatchToast, findsOneWidget);

      await tester.tap(_find('other'));
      await _settle(tester);
      expect(_looksRecording(tester, 'other'), isTrue);
      expect(_homeBanner, findsNothing);
      await _hearNothing(tester);
      expect(_looksRecording(tester, 'other'), isFalse);
    }
    expect(_listens, 4);
    await _finish(tester);
  });

  testWidgets('tapping a second mic while the first one listens', (
    tester,
  ) async {
    await _show(tester, [_mic('a'), _mic('b')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    expect(_looksRecording(tester, 'a'), isTrue);

    await tester.tap(_find('b'));
    await _settle(tester);
    expect(_looksRecording(tester, 'a'), isFalse);
    expect(_looksRecording(tester, 'b'), isTrue);
    expect(_recording, isTrue);
    expect(_listens, 2);

    await _hearNothing(tester);
    expect(_looksRecording(tester, 'b'), isFalse);
    await _finish(tester);
  });

  testWidgets('a mic that goes away does not stop the one listening', (
    tester,
  ) async {
    await _show(tester, [_mic('a'), _mic('b')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    await _hearNothing(tester);
    await tester.tap(_find('b'));
    await _settle(tester);

    await _show(tester, [_mic('b')]);
    expect(_find('a'), findsNothing);
    expect(_recording, isTrue);
    expect(_looksRecording(tester, 'b'), isTrue);

    // The listening one going away does stop the phone.
    await _show(tester, []);
    expect(_recording, isFalse);
    await _finish(tester);
  });

  testWidgets('the assistant chat mic stops too, before and after others', (
    tester,
  ) async {
    const tts = MethodChannel('flutter_tts');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(tts, (_) async => 1);
    // Wide: the test font is about twice as wide as the app's.
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _show(tester, [
      _mic('other'),
      const Expanded(child: ChatBotAiChatScreen()),
    ]);
    final chatStop = find.byIcon(Icons.stop_circle_rounded);
    for (var round = 0; round < 2; round++) {
      await tester.tap(_find('other'));
      await _settle(tester);
      await _hearNothing(tester);
      expect(_looksRecording(tester, 'other'), isFalse);
      await _waitForToastToGo(tester);

      await tester.tap(find.byIcon(Icons.mic_none));
      await _settle(tester);
      expect(chatStop, findsOneWidget);
      await _hearNothing(tester);
      expect(chatStop, findsNothing);
    }
    expect(_listens, 4);
    await _finish(tester);
  });
}
