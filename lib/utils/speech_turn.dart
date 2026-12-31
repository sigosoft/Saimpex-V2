import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// One mic's use of the phone's speech service. Every mic must go through it.
///
/// [SpeechToText] is a single object for the whole app, and its `initialize`
/// keeps the status and error listeners of the first caller. Without this, a
/// mic used later never learns that listening ended and keeps its recording
/// look. [start] hands the listeners to the mic that listens now.
class SpeechTurn {
  static SpeechTurn? _current;

  final SpeechToText _speech = SpeechToText();
  VoidCallback? _onTaken;

  /// False once another mic took over, or after [dispose].
  bool get isCurrent => identical(_current, this);

  /// Call before every `listen`; true when speech can be used. If another mic
  /// was listening it is stopped first and its [onTaken] resets its look.
  /// Check [isCurrent] afterwards: a third mic may have been tapped, or the
  /// page closed, while this waited.
  Future<bool> start({
    required SpeechErrorListener onError,
    required SpeechStatusListener onStatus,
    required VoidCallback onTaken,
  }) async {
    final previous = _current;
    _current = this;
    _onTaken = onTaken;
    if (previous != null && !identical(previous, this)) {
      previous._onTaken?.call();
      // Android refuses to listen while it is still recording.
      await _speech.cancel();
      if (!isCurrent) return false;
    }
    _speech.errorListener = onError;
    _speech.statusListener = onStatus;
    return _speech.initialize(onError: onError, onStatus: onStatus);
  }

  /// Stops listening, unless another mic is the one listening.
  void dispose() {
    if (!isCurrent) return;
    _current = null;
    _speech.errorListener = null;
    _speech.statusListener = null;
    _speech.cancel();
  }
}
