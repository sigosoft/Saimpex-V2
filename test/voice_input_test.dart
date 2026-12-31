// Several mics in one app: the speech plugin is one shared object, so its
// status and errors must reach the mic that is listening now, not the first
// one used since the app opened. The mics are the real widgets on top of a
// fake speech channel that answers like the Android plugin.

import 'dart:async';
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

/// The plugin believes that the phone is recording. A late error makes it
/// wrong, and then it no longer passes on a stop or cancel.
bool _pluginListening = false;

/// Android reports the end of a stopped or cancelled recording only after it
/// answered the call. False is a phone that sends nothing more.
bool _sendsLateError = true;

/// The plugin's native calls, in order.
final _calls = <String>[];

/// How many times the phone started recording.
int _listens = 0;

Future<void> _send(String method, String argument) =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          _speech.name,
          _speech.codec.encodeMethodCall(MethodCall(method, argument)),
          (_) {},
        );

Future<void> _sendError(String code) =>
    _send('notifyError', jsonEncode({'errorMsg': code, 'permanent': true}));

/// The last error of a recording that was stopped or cancelled. The plugin
/// can not tell which recording it belongs to.
void _sendErrorLater(String code, Duration after) {
  if (!_sendsLateError) return;
  Timer(after, () async {
    if (_pluginListening) {
      _pluginListening = false;
      await _send('notifyStatus', 'notListening');
      await _send('notifyStatus', 'doneNoResult');
    }
    await _sendError(code);
  });
}

Future<void> _endRecording() async {
  _recording = false;
  _pluginListening = false;
  await _send('notifyStatus', 'notListening');
  await _send('notifyStatus', 'doneNoResult');
}

Future<Object?> _phone(MethodCall call) async {
  _calls.add(call.method);
  switch (call.method) {
    case 'listen':
      if (_pluginListening) return false;
      _recording = true;
      _pluginListening = true;
      _listens++;
      await _send('notifyStatus', 'listening');
    case 'stop':
      if (!_pluginListening) return false;
      await _endRecording();
      _sendErrorLater('error_no_match', const Duration(milliseconds: 250));
    case 'cancel':
      if (!_pluginListening) return false;
      await _endRecording();
      _sendErrorLater('error_client', const Duration(milliseconds: 100));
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
  await _sendError('error_no_match');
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

Finder get _unavailableToast =>
    find.text('core_home_search_voice_unavailable'.tr);

Finder get _allowMicToast => find.text('core_home_search_allow_mic'.tr);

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
    _pluginListening = false;
    _sendsLateError = true;
    _calls.clear();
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

  /// [name] records and keeps doing so, and it is the only one that can.
  Future<void> expectOnlyRecording(WidgetTester tester, String name) async {
    await _settle(tester);
    expect(_looksRecording(tester, name), isTrue);
    expect(_recording, isTrue);
    expect(_unavailableToast, findsNothing);
    expect(_noMatchToast, findsNothing);
    expect(_allowMicToast, findsNothing);

    // Tapping it again really stops the phone.
    await tester.tap(_find(name));
    await _settle(tester);
    expect(_looksRecording(tester, name), isFalse);
    expect(_recording, isFalse);
  }

  testWidgets('the late error of the first mic does not end the second', (
    tester,
  ) async {
    await _show(tester, [const HomeSearchBox(), _mic('b')]);
    await tester.tap(_homeMic);
    await _settle(tester);
    expect(_homeBanner, findsOneWidget);

    await tester.tap(_find('b'));
    await _settle(tester);
    expect(_homeBanner, findsNothing);
    await expectOnlyRecording(tester, 'b');
    expect(_listens, 2);
    await _finish(tester);
  });

  testWidgets('a third mic tapped while the second one waits', (tester) async {
    await _show(tester, [_mic('a'), _mic('b'), _mic('c')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    await tester.tap(_find('b'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(_find('c'));
    await tester.pump(const Duration(milliseconds: 20));
    expect(_looksRecording(tester, 'b'), isFalse);
    expect(_listens, 1);

    await expectOnlyRecording(tester, 'c');
    expect(_looksRecording(tester, 'b'), isFalse);
    expect(_listens, 2);
    await _finish(tester);
  });

  testWidgets('the page closes while its mic waits', (tester) async {
    await _show(tester, [_mic('a'), _mic('b')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    await tester.tap(_find('b'));
    await tester.pump(const Duration(milliseconds: 20));
    await _show(tester, [_mic('a')]);
    await _settle(tester);
    expect(_recording, isFalse);
    expect(_listens, 1);
    await _finish(tester);
  });

  testWidgets('a page closed while recording, then the next page mic', (
    tester,
  ) async {
    await _show(tester, [_mic('a')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    await tester.pumpWidget(
      GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('en'),
        home: Scaffold(body: _mic('b')),
      ),
    );
    await tester.tap(_find('b'));
    await expectOnlyRecording(tester, 'b');
    expect(_listens, 2);
    await _finish(tester);
  });

  testWidgets('a mic stopped and tapped again at once', (tester) async {
    await _show(tester, [_mic('a')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    await tester.tap(_find('a'));
    await tester.pump(const Duration(milliseconds: 20));
    expect(_recording, isFalse);
    await tester.tap(_find('a'));
    await expectOnlyRecording(tester, 'a');
    expect(_listens, 2);
    await _finish(tester);
  });

  testWidgets('a mic tapped again while the silence is still reported', (
    tester,
  ) async {
    await _show(tester, [_mic('a')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    // The plugin's own stop after silence: the error comes a moment later.
    await _endRecording();
    _sendErrorLater('error_no_match', const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 20));
    expect(_looksRecording(tester, 'a'), isFalse);

    await tester.tap(_find('a'));
    await expectOnlyRecording(tester, 'a');
    expect(_listens, 2);
    await _finish(tester);
  });

  testWidgets('the waiting mic tapped off, or off and on', (tester) async {
    await _show(tester, [_mic('a'), _mic('b')]);
    for (final taps in [2, 3]) {
      _listens = 0;
      await tester.tap(_find('a'));
      await _settle(tester);
      for (var i = 0; i < taps; i++) {
        await tester.tap(_find('b'));
        await tester.pump(const Duration(milliseconds: 20));
      }
      if (taps == 3) {
        await expectOnlyRecording(tester, 'b');
        expect(_listens, 2);
      } else {
        await _settle(tester);
        expect(_looksRecording(tester, 'b'), isFalse);
        expect(_recording, isFalse);
        expect(_listens, 1);
      }
    }
    expect(_calls.where((call) => call == 'listen'), hasLength(3));
    await _finish(tester);
  });

  testWidgets('a phone without a late error is held up only shortly', (
    tester,
  ) async {
    _sendsLateError = false;
    await _show(tester, [_mic('a'), _mic('b')]);
    await tester.tap(_find('a'));
    await _settle(tester);
    await tester.tap(_find('b'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(_looksRecording(tester, 'b'), isTrue);
    expect(_listens, 1);
    await tester.pump(const Duration(milliseconds: 310));
    expect(_listens, 2);
    await expectOnlyRecording(tester, 'b');
    // The speech service is shared by the tests: leave nothing open.
    await _sendError('error_no_match');
    await _finish(tester);
  });

  testWidgets('no wait when nothing was recording', (tester) async {
    await _show(tester, [_mic('a'), _mic('b')]);
    await tester.tap(_find('a'));
    await tester.pump();
    expect(_listens, 1);
    await _settle(tester);
    await _hearNothing(tester);
    await _waitForToastToGo(tester);
    await tester.tap(_find('b'));
    await tester.pump();
    expect(_listens, 2);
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
