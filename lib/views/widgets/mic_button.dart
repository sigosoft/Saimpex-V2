import 'package:flutter/material.dart';

/// A round mic button that gives visible feedback while recording: it grows
/// and a soft ring pulses around it. When [listening] turns off it shrinks
/// back to its normal size.
class MicButton extends StatefulWidget {
  const MicButton({
    super.key,
    required this.listening,
    required this.onTap,
    this.size = 30,
    this.iconSize = 16,
    this.idleColor = const Color(0xFFFFF0EA),
    this.idleIconColor = const Color(0xFFFF5216),
  });

  final bool listening;
  final VoidCallback onTap;

  /// Diameter when not recording.
  final double size;
  final double iconSize;
  final Color idleColor;
  final Color idleIconColor;

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton>
    with SingleTickerProviderStateMixin {
  static const Color _active = Color(0xFFFF5216);

  // Created in initState, not on first use: a mic that was never used would
  // otherwise create it inside dispose(), which throws and leaves the closing
  // page half removed.
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.listening) _pulse.repeat();
  }

  @override
  void didUpdateWidget(covariant MicButton old) {
    super.didUpdateWidget(old);
    if (widget.listening == old.listening) return;
    if (widget.listening) {
      _pulse.repeat();
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listening = widget.listening;
    final grown = widget.size * 1.35;
    // The slot keeps the layout stable: only the circle inside grows.
    final slot = grown + 14;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: OverflowBox(
          minWidth: slot,
          maxWidth: slot,
          minHeight: slot,
          maxHeight: slot,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (listening)
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) {
                    final t = Curves.easeOut.transform(_pulse.value);
                    final d = grown + (slot - grown) * t;
                    return Container(
                      width: d,
                      height: d,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _active.withValues(alpha: 0.28 * (1 - t)),
                      ),
                    );
                  },
                ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: listening ? grown : widget.size,
                height: listening ? grown : widget.size,
                decoration: BoxDecoration(
                  color: listening ? _active : widget.idleColor,
                  shape: BoxShape.circle,
                  // Always the same shadow, only its strength changes, so the
                  // grow/shrink animation never interpolates to "no shadow".
                  boxShadow: [
                    BoxShadow(
                      color: _active.withValues(alpha: listening ? 0.4 : 0),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                  color: listening ? Colors.white : widget.idleIconColor,
                  size: listening ? widget.iconSize * 1.25 : widget.iconSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
