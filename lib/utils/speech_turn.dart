import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

/// One mic's use of the phone's speech service. Every mic must go through it.
///
/// [SpeechToText] is a single object for the whole app, and its `initialize`
/// keeps the status and error listeners of the first caller. Without this, a
/// mic used later never learns that listening ended and keeps its recording
/// look. [start] hands the listeners to the mic that listens now.
class SpeechTurn {
  static SpeechTurn? _current;

  /// Counts the calls of [start] and [dispose]; an older [start] that is still
  /// waiting gives up when it changes.
  static int _calls = 0;

  final SpeechToText _speech = SpeechToText();
  VoidCallback? _onTaken;

  /// Call before every `listen`. True when speech can be used, false when it
  /// can not (no permission), and null when this tap no longer counts: another
  /// mic was tapped, this one was tapped again, or the page closed while this
  /// waited. Do nothing then.
  ///
  /// If another mic was listening it is stopped first and its [onTaken] resets
  /// its look.
  Future<bool?> start({
    required SpeechErrorListener onError,
    required SpeechStatusListener onStatus,
    required VoidCallback onTaken,
  }) async {
    final call = ++_calls;
    final previous = _current;
    final takesOver = previous != null && !identical(previous, this);
    _current = this;
    _onTaken = onTaken;
    if (takesOver) previous._onTaken?.call();
    if (takesOver || _PhoneRecording.isOpen || _speech.isListening) {
      // What the last recording still reports is not for this mic.
      _speech.errorListener = null;
      _speech.statusListener = null;
      // Android refuses to listen while it is still recording. Also when it
      // stopped already: the plugin then drops the error that is on its way.
      await _speech.cancel();
      if (call != _calls) return null;
      await _PhoneRecording.closed();
      if (call != _calls) return null;
    }
    _speech.errorListener = onError;
    _speech.statusListener = onStatus;
    final ready = await _speech.initialize(
      onError: onError,
      onStatus: onStatus,
    );
    _PhoneRecording.watch();
    return call == _calls ? ready : null;
  }

  /// Stops listening, unless another mic is the one listening.
  void dispose() {
    if (!identical(_current, this)) return;
    _calls++;
    _current = null;
    _speech.errorListener = null;
    _speech.statusListener = null;
    _speech.cancel();
  }
}

/// Knows whether the phone is really done with the last recording.
///
/// A recording that is stopped or cancelled still sends one last error (or its
/// final words), on Android a moment after `cancel()` and `stop()` returned.
/// If the next recording has started by then, the plugin takes the error for
/// that one: its mic stops looking like recording while the phone records on,
/// and can no longer be stopped. So the next one waits for it.
///
/// The plugin hides that error from its own listeners, hence the look at the
/// messages from the phone, one level below [SpeechToText].
class _PhoneRecording {
  /// For a phone that sends nothing: long enough for Android's error after a
  /// stop (0.1 to 0.3 s on a Vivo V2239), short enough not to be noticed much.
  static const _longestWait = Duration(milliseconds: 600);

  /// Open from the moment the phone listens until its last message.
  static Completer<void>? _open;

  /// Runs since the phone stopped listening.
  static final Stopwatch _sinceStop = Stopwatch();

  static void Function(String)? _pluginOnStatus;
  static void Function(String)? _pluginOnError;
  static void Function(String)? _pluginOnWords;

  static bool get isOpen => _open != null;

  /// Call after the plugin's `initialize`, which sets its own handlers.
  static void watch() {
    final phone = SpeechToTextPlatform.instance;
    if (phone.onError == _onError) return;
    _pluginOnStatus = phone.onStatus;
    _pluginOnError = phone.onError;
    _pluginOnWords = phone.onTextRecognition;
    phone.onStatus = _onStatus;
    phone.onError = _onError;
    phone.onTextRecognition = _onWords;
  }

  /// Waits for the last message of a recording that was stopped.
  static Future<void> closed() async {
    final open = _open;
    if (open == null) return;
    final left = _longestWait - _sinceStop.elapsed;
    if (left > Duration.zero) {
      await open.future.timeout(left, onTimeout: () {});
    }
    if (identical(_open, open)) _close('nothing more, waited long enough');
  }

  // In each of these the plugin goes first: it must have dropped the message
  // before the next recording starts.

  static void _onStatus(String status) {
    _pluginOnStatus?.call(status);
    if (status == SpeechToText.listeningStatus) {
      _open = Completer<void>();
      _sinceStop
        ..stop()
        ..reset();
    } else if (isOpen) {
      _sinceStop.start();
    }
  }

  static void _onError(String error) {
    _pluginOnError?.call(error);
    _close(error);
  }

  static void _onWords(String words) {
    _pluginOnWords?.call(words);
    if (!isOpen) return;
    final result = SpeechRecognitionResult.fromJson(
      jsonDecode(words) as Map<String, dynamic>,
    );
    if (result.finalResult) _close('final words');
  }

  static void _close(String lastMessage) {
    if (kDebugMode) {
      debugPrint(
        'Speech: ${isOpen ? 'recording closed' : 'late message'} '
        '${_sinceStop.elapsedMilliseconds} ms after it stopped: $lastMessage',
      );
    }
    _open?.complete();
    _open = null;
  }
}
