import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../utils/voice_input.dart';
import '../all_search_screen.dart';
import 'mic_button.dart';

/// The mic in a page's search bar: tap to listen (the first tap asks for
/// microphone access), the heard words fill [controller] as they come, and
/// when the phrase is final [onSearch] runs the page's own search with it.
/// It grows with a pulse while recording and shrinks back when it stops, the
/// same as the Home search box. One widget for every search bar, so they all
/// behave the same.
class SearchMicButton extends StatefulWidget {
  const SearchMicButton({
    super.key,
    required this.controller,
    this.onSearch,
    this.append = false,
    this.size = 30,
    this.iconSize = 16,
    this.idleColor = const Color(0xFFFFF0EA),
    this.idleIconColor = const Color(0xFFFF5216),
  });

  final TextEditingController controller;

  /// Runs the page's search with the final text (what pressing the keyboard's
  /// search key does). Leave null when the page already reacts to the
  /// controller changing.
  final ValueChanged<String>? onSearch;

  /// For a notes box: the heard words are added after what is already typed
  /// instead of replacing it.
  final bool append;

  /// For a search bar the page has no search of its own for: opens the
  /// app-wide search (the same results as Home's search box) with the text.
  static void openGlobalSearch(String text) {
    final keyword = text.trim();
    if (keyword.isEmpty) return;
    Get.to(() => AllSearchScreen(initialKeyword: keyword));
  }

  /// Diameter when not recording.
  final double size;
  final double iconSize;
  final Color idleColor;
  final Color idleIconColor;

  @override
  State<SearchMicButton> createState() => _SearchMicButtonState();
}

class _SearchMicButtonState extends State<SearchMicButton> {
  final VoiceInput _voice = VoiceInput();
  String _base = '';

  @override
  void dispose() {
    _voice.dispose();
    super.dispose();
  }

  void _fill(String words) {
    final text = widget.append && _base.isNotEmpty ? '$_base $words' : words;
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _toggle() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_voice.listening.value) _base = widget.controller.text.trim();
    _voice.toggle(
      onWords: (words, isFinal) {
        if (!mounted) return;
        _fill(words);
        if (isFinal) widget.onSearch?.call(widget.controller.text.trim());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _voice.listening,
      builder: (context, listening, _) => MicButton(
        listening: listening,
        onTap: _toggle,
        size: widget.size,
        iconSize: widget.iconSize,
        idleColor: widget.idleColor,
        idleIconColor: widget.idleIconColor,
      ),
    );
  }
}
