import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'speech_turn.dart';
import 'toast_helper.dart';

/// Speech-to-text for a mic button next to a text field (menu search, order
/// notes). The first tap asks for microphone access; tapping again stops.
/// [listening] drives the button's recording state.
class VoiceInput {
  VoiceInput();

  final SpeechToText _speech = SpeechToText();
  final SpeechTurn _turn = SpeechTurn();
  final ValueNotifier<bool> listening = ValueNotifier(false);

  bool _ready = false;
  bool _heardListening = false;
  bool _disposed = false;

  void dispose() {
    _disposed = true;
    _turn.dispose();
    listening.dispose();
  }

  void _stopUi() {
    if (_disposed) return;
    _heardListening = false;
    listening.value = false;
  }

  /// Starts or stops listening. [onWords] gets the words heard so far (and
  /// again with the final text, [isFinal] true).
  Future<void> toggle({
    required void Function(String words, bool isFinal) onWords,
  }) async {
    if (listening.value) {
      _stopUi();
      if (_ready) await _speech.stop();
      return;
    }

    listening.value = true;
    // Tapped again while it waits: there is nothing of this mic to stop yet.
    _ready = false;
    final bool? ready;
    try {
      ready = await _turn.start(
        onTaken: _stopUi,
        onError: (error) {
          _stopUi();
          if (error.errorMsg == 'error_no_match' ||
              error.errorMsg == 'error_speech_timeout') {
            showAppToast('core_home_search_no_match'.tr);
            return;
          }
          showAppToast('core_home_search_voice_unavailable'.tr);
        },
        onStatus: (status) {
          if (status == 'listening') {
            _heardListening = true;
            listening.value = true;
            return;
          }
          if (_heardListening &&
              (status == 'done' || status == 'notListening')) {
            _stopUi();
          }
        },
      );
    } on MissingPluginException {
      _stopUi();
      showAppToast('core_home_search_restart_app'.tr);
      return;
    } catch (_) {
      _stopUi();
      showAppToast('core_home_search_voice_unavailable'.tr);
      return;
    }
    if (ready == null) return;
    _ready = ready;
    if (!_ready) {
      _stopUi();
      showAppToast('core_home_search_allow_mic'.tr);
      return;
    }
    if (!listening.value) return;

    try {
      await _speech.listen(
        onResult: (result) {
          final words = result.recognizedWords.trim();
          if (words.isNotEmpty) onWords(words, result.finalResult);
          if (result.finalResult) _stopUi();
        },
        listenOptions: SpeechListenOptions(
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
          listenMode: ListenMode.dictation,
          cancelOnError: true,
          partialResults: true,
        ),
      );
    } on MissingPluginException {
      _stopUi();
      showAppToast('core_home_search_restart_app'.tr);
    } catch (_) {
      _stopUi();
      showAppToast('core_home_search_voice_unavailable'.tr);
    }
  }
}
