import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../utils/app_fonts.dart';
import 'motion.dart';

/// Shown while a photo search runs (4–9 s on the server): the photo in a card
/// with a scan line sweeping over it, corner brackets that pulse, and a status
/// line that changes every couple of seconds. With "reduce motion" on, the
/// photo and the text stay still. No Figma screen; built in the search
/// screen's colours.
class ImageSearchScanning extends StatefulWidget {
  const ImageSearchScanning({super.key, required this.imagePath});

  final String imagePath;

  @override
  State<ImageSearchScanning> createState() => _ImageSearchScanningState();
}

class _ImageSearchScanningState extends State<ImageSearchScanning>
    with SingleTickerProviderStateMixin {
  static const _orange = Color(0xFFFF5216);
  static const _steps = [
    'search_image_scanning_1',
    'search_image_scanning_2',
    'search_image_scanning_3',
  ];

  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  Timer? _stepTimer;
  int _step = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _scan.stop();
      _stepTimer?.cancel();
      _stepTimer = null;
    } else {
      if (!_scan.isAnimating) _scan.repeat(reverse: true);
      // The last step stays: the search may take longer than the steps.
      _stepTimer ??= Timer.periodic(const Duration(milliseconds: 2400), (t) {
        if (!mounted) return;
        if (_step >= _steps.length - 1) {
          t.cancel();
          return;
        }
        setState(() => _step++);
      });
    }
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    final size = (MediaQuery.sizeOf(context).width * 0.62).clamp(180.0, 280.0);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: AnimatedBuilder(
                animation: _scan,
                builder: (context, _) {
                  final t = Curves.easeInOut.transform(_scan.value);
                  return Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                const ColoredBox(color: Color(0xFFF3E9DF)),
                                Image.file(
                                  File(widget.imagePath),
                                  fit: BoxFit.cover,
                                  // Decoding takes a moment: fade the photo in
                                  // over a warm placeholder instead of popping.
                                  frameBuilder: (context, child, frame, sync) =>
                                      sync
                                      ? child
                                      : AnimatedOpacity(
                                          opacity: frame == null ? 0 : 1,
                                          duration: Motion.normal,
                                          child: child,
                                        ),
                                  errorBuilder: (_, _, _) => Container(
                                    color: const Color(0xFFF3E9DF),
                                    child: const Icon(
                                      Icons.image_outlined,
                                      color: Color(0xFFA59A94),
                                      size: 48,
                                    ),
                                  ),
                                ),
                                // Light veil so the scan line stands out.
                                Container(color: Colors.white.withValues(alpha: 0.12)),
                                if (!reduced) _scanLine(t, size - 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _CornersPainter(
                            color: _orange,
                            // Brackets breathe in and out with the scan.
                            inset: reduced ? 2 : 2 + 4 * t,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            AnimatedSwitcher(
              duration: reduced ? Duration.zero : Motion.normal,
              // Only the new line is shown, fading in: the old one is removed at
              // once so the two lines never overlap.
              layoutBuilder: (current, previous) =>
                  current ?? const SizedBox.shrink(),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.3),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: Text(
                _steps[_step].tr,
                key: ValueKey(_step),
                textAlign: TextAlign.center,
                style: AppFonts.outfit(
                  color: const Color(0xFF3D2C22),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 14),
            _Dots(controller: _scan, reduced: reduced),
          ],
        ),
      ),
    );
  }

  /// A soft orange band with a bright edge, moving top to bottom and back.
  Widget _scanLine(double t, double height) {
    const band = 56.0;
    final top = -band / 2 + t * height;
    return Positioned(
      left: 0,
      right: 0,
      top: top,
      height: band,
      child: IgnorePointer(
        child: Column(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      _orange.withValues(alpha: 0),
                      _orange.withValues(alpha: 0.28),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              height: 2.5,
              decoration: BoxDecoration(
                color: _orange,
                boxShadow: [
                  BoxShadow(
                    color: _orange.withValues(alpha: 0.6),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      _orange.withValues(alpha: 0.28),
                      _orange.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three dots that rise one after another.
class _Dots extends StatelessWidget {
  const _Dots({required this.controller, required this.reduced});

  final AnimationController controller;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Transform.translate(
                offset: Offset(
                  0,
                  reduced
                      ? 0
                      : -4 *
                          (1 - ((controller.value * 3 - i).abs()).clamp(0.0, 1.0)),
                ),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF5216).withValues(alpha: 0.35 + 0.2 * i),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Four rounded corner brackets around the photo, like a camera viewfinder.
class _CornersPainter extends CustomPainter {
  _CornersPainter({required this.color, required this.inset});

  final Color color;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const arm = 28.0;
    const r = 14.0;
    final l = inset, t = inset, rt = size.width - inset, b = size.height - inset;

    Path corner(double x, double y, double dx, double dy) => Path()
      ..moveTo(x, y + dy * arm)
      ..lineTo(x, y + dy * r)
      ..arcToPoint(
        Offset(x + dx * r, y),
        radius: const Radius.circular(r),
        clockwise: dx * dy > 0,
      )
      ..lineTo(x + dx * arm, y);

    canvas
      ..drawPath(corner(l, t, 1, 1), paint)
      ..drawPath(corner(rt, t, -1, 1), paint)
      ..drawPath(corner(l, b, 1, -1), paint)
      ..drawPath(corner(rt, b, -1, -1), paint);
  }

  @override
  bool shouldRepaint(_CornersPainter old) =>
      old.inset != inset || old.color != color;
}
