import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../constants/colors.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../chatbot_ai_chat_screen.dart';
import 'chatbot_welcome_sheet.dart';

class ChatBotHead extends StatefulWidget {
  final Duration idleTimeoutDuration;

  const ChatBotHead({
    super.key,
    this.idleTimeoutDuration = const Duration(seconds: 5),
  });

  @override
  State<ChatBotHead> createState() => _ChatBotHeadState();
}

class _ChatBotHeadState extends State<ChatBotHead>
    with TickerProviderStateMixin {
  static const double _expandedSize = 55;
  static const double _shrunkSize = 38;
  static const double _dragThreshold = 8;

  /// App bottom nav stack (~109) + SafeArea padding gap (10) + margin.
  /// Only used for the start position, which must not change.
  static const double _navBarClearance = 130;

  /// Bottom inset the nav bar adds under itself (same MediaQuery as the head,
  /// both sit in Home's Stack). Set on every build.
  double _navInset = 0;

  /// Space below the circle for the "How can I help you?" bubble.
  static const double _bubbleClearance = 48;

  bool _isShrunk = false;
  bool _hasPosition = false;
  bool _didDrag = false;

  /// A tap is opening the welcome sheet or the chat; further taps wait.
  bool _opening = false;

  /// Screen position of the avatar circle center — stays fixed on shrink/expand.
  Offset _center = Offset.zero;
  Offset _panStartGlobal = Offset.zero;

  Timer? _idleTimer;

  late AnimationController _sizeController;
  late AnimationController _bubbleController;
  late AnimationController _floatController;
  late AnimationController _glowController;

  late Animation<double> _sizeAnimation;
  late Animation<double> _bubbleAnimation;
  late Animation<double> _floatAnimation;
  late Animation<double> _glowAnimation;

  @override
  void initState() {
    super.initState();

    _sizeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _sizeAnimation = Tween<double>(begin: _expandedSize, end: _shrunkSize)
        .animate(
          CurvedAnimation(parent: _sizeController, curve: Curves.easeInOutBack),
        );

    _bubbleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _bubbleAnimation = CurvedAnimation(
      parent: _bubbleController,
      curve: Curves.easeOut,
    );
    _bubbleController.forward();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _floatAnimation = Tween<double>(begin: 0, end: -10).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );

    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _glowAnimation = Tween<double>(begin: 2, end: 12).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    _startIdleTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = MediaQuery.sizeOf(context);
    // The first frame can report a 0 size; placing the head then put it
    // off-screen for good. Wait for the real size (this runs again when the
    // size arrives, because sizeOf registered the dependency).
    if (!_hasPosition && !screen.isEmpty) {
      final padding = MediaQuery.paddingOf(context);
      // Bottom-end (right in EN/FR, left in AR), fully above bottom nav +
      // help bubble. Same start position as before; _center is in screen
      // (left-based) coordinates so dragging follows the finger in RTL too.
      final fromStart = screen.width - 8 - (_expandedSize / 2);
      final isRtl = Directionality.of(context) == TextDirection.rtl;
      _center = Offset(
        isRtl ? screen.width - fromStart : fromStart,
        screen.height -
            padding.bottom -
            _navBarClearance -
            _bubbleClearance -
            (_expandedSize / 2),
      );
      _hasPosition = true;
    }
  }

  void _startIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = Timer(widget.idleTimeoutDuration, _shrink);
  }

  void _shrink() {
    if (!mounted || _isShrunk) return;
    setState(() {
      _isShrunk = true;
    });
    _bubbleController.reverse();
    _sizeController.forward();
    _floatController.repeat(reverse: true);
    _glowController.repeat(reverse: true);
  }

  void _restore() {
    if (!mounted) return;
    setState(() {
      _isShrunk = false;
    });
    _sizeController.reverse();
    _bubbleController.forward();
    _floatController.stop();
    _glowController.stop();
    _startIdleTimer();
  }

  /// Lowest point the head's bottom edge may reach: exactly the top edge of
  /// the bottom nav's white bar, or the top of the raised Services disc when
  /// the head is over the middle, so it touches the nav but never covers it.
  double _bottomLimit(Size screen, double headSize) {
    final barTop = screen.height - AppBottomNavBar.barHeight - _navInset;
    final overDisc =
        (_center.dx - screen.width / 2).abs() <
        AppBottomNavBar.discOuterSize / 2 + headSize / 2;
    return overDisc ? barTop - AppBottomNavBar.discOverhang : barTop;
  }

  /// The head can go to the top, left and right edges, and down to just above
  /// the bottom nav; the help bubble moves itself to stay visible.
  void _clampCenter(Size screen, EdgeInsets padding, double headSize) {
    final half = headSize / 2;
    const edge = 4.0;
    final minX = half + edge;
    final maxX = screen.width - half - edge;
    final minY = padding.top + half + edge;
    final maxY = _bottomLimit(screen, headSize) - half;

    _center = Offset(
      _center.dx.clamp(minX, math.max(minX, maxX)),
      _center.dy.clamp(minY, math.max(minY, maxY)),
    );
  }

  /// Bubble goes above the circle when there is no room for it between the
  /// circle and the bottom nav.
  bool _bubbleAbove(Size screen, EdgeInsets padding, double headSize) =>
      _center.dy + headSize / 2 + _bubbleClearance >
      _bottomLimit(screen, headSize);

  Future<void> _onTap() async {
    // One tap opens the assistant in either state. The head shrinks after a
    // few idle seconds, and a first tap that only grew it back read as "the
    // button does nothing" on the phone.
    if (_opening) return;
    _opening = true;
    try {
      await _openAssistant();
    } finally {
      _opening = false;
    }
  }

  Future<void> _openAssistant() async {
    HapticFeedback.lightImpact();

    // A tap on the shrunk (idle) head brings it back to full size and opens
    // the chat in the same tap; it used to only grow, which looked like the
    // button did nothing.
    if (_isShrunk) _restore();
    _idleTimer?.cancel(); // _restore restarts it; the chat is about to open

    if (!mounted) return;

    // Welcome / language bottom sheet first
    final languageCode = await showChatBotWelcomeSheet(context);
    if (!mounted) return;

    if (languageCode == null) {
      _restore();
      return;
    }

    final result = await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) =>
            ChatBotAiChatScreen(languageCode: languageCode),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.fastOutSlowIn;
          final tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
    );

    if (result == 'timeout') {
      _shrink();
    } else {
      _restore();
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _sizeController.dispose();
    _bubbleController.dispose();
    _floatController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Clamp to the box the head is drawn in, not the whole screen: on Home it
    // sits inside a SafeArea, so the box is shorter than the screen and a
    // screen-based limit let it slide below the bottom and vanish.
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = MediaQuery.sizeOf(context);
        final area = Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : screen.width,
          constraints.hasBoundedHeight ? constraints.maxHeight : screen.height,
        );
        _navInset = MediaQuery.viewPaddingOf(context).bottom;
        return _buildHead(area, MediaQuery.paddingOf(context));
      },
    );
  }

  Widget _buildHead(Size screen, EdgeInsets padding) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        _sizeController,
        _bubbleController,
        _floatController,
        _glowController,
      ]),
      builder: (context, child) {
        final size = _sizeAnimation.value;
        final floatOffset = _isShrunk ? _floatAnimation.value : 0.0;
        final glowRadius = _isShrunk ? _glowAnimation.value : 0.0;

        // Keep circle center fixed while size / bubble change
        final left = _center.dx - (size / 2);
        final top = _center.dy - (size / 2) + floatOffset;

        // Bubble side: start under the circle near the left edge, end under
        // it near the right edge, centered otherwise, so it never leaves
        // the screen.
        final third = screen.width / 3;
        final bubbleX = _center.dx < third
            ? 0.0
            : (_center.dx > screen.width - third ? -1.0 : -0.5);
        final bubbleLeft = _center.dx < third
            ? 0.0
            : (_center.dx > screen.width - third ? size : size / 2);
        final bubbleAbove = _bubbleAbove(screen, padding, size);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: left,
              top: top,
              // The head claims the touch as soon as the finger lands on it,
              // so a list scrolling underneath (Trending, Under 30) can't
              // take the drag over. A touch that doesn't move is the tap.
              child: RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  _EagerPanGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        _EagerPanGestureRecognizer
                      >(_EagerPanGestureRecognizer.new, (recognizer) {
                        recognizer
                          ..onStart = (details) {
                            _didDrag = false;
                            _panStartGlobal = details.globalPosition;
                            _idleTimer?.cancel();
                            _floatController.stop();
                          }
                          ..onUpdate = (details) {
                            final distance =
                                (details.globalPosition - _panStartGlobal)
                                    .distance;
                            if (distance > _dragThreshold) {
                              _didDrag = true;
                            }
                            setState(() {
                              _center += details.delta;
                              _clampCenter(screen, padding, size);
                            });
                          }
                          ..onEnd = (_) {
                            if (_didDrag) {
                              if (_isShrunk) {
                                _floatController.repeat(reverse: true);
                              }
                              _startIdleTimer();
                            } else {
                              _onTap();
                            }
                          };
                      }),
                },
                child: RepaintBoundary(
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            color: AppColors.primaryOrange,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryOrange.withValues(
                                  alpha: 0.4,
                                ),
                                blurRadius: 15,
                                spreadRadius: 2,
                                offset: const Offset(0, 4),
                              ),
                              if (_isShrunk)
                                BoxShadow(
                                  color: AppColors.primaryOrange.withValues(
                                    alpha: 0.6,
                                  ),
                                  blurRadius: glowRadius,
                                  spreadRadius: glowRadius / 2,
                                ),
                            ],
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(size * 0.12),
                            child: Image.asset(
                              'lib/assets/images/chatbot.png',
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return Icon(
                                  Icons.smart_toy_rounded,
                                  color: Colors.white,
                                  size: size * 0.5,
                                );
                              },
                            ),
                          ),
                        ),
                        // Bubble hangs below (or above, near the bottom
                        // edge) without moving the circle
                        if (_bubbleAnimation.value > 0)
                          Positioned(
                            top: bubbleAbove ? null : size + 8,
                            bottom: bubbleAbove ? size + 8 : null,
                            left: bubbleLeft,
                            child: FractionalTranslation(
                              translation: Offset(bubbleX, 0),
                              child: Opacity(
                                opacity: _bubbleAnimation.value,
                                child: Transform.scale(
                                  scale: _bubbleAnimation.value,
                                  alignment: bubbleAbove
                                      ? Alignment.bottomCenter
                                      : Alignment.topCenter,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 15,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(40),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AppColors.primaryOrange
                                              .withValues(alpha: 0.3),
                                          blurRadius: 12,
                                          spreadRadius: 1,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      'core_chatbot_help_bubble'.tr,
                                      style: GoogleFonts.rubik(
                                        color: Colors.black,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Pan that wins the gesture arena on touch-down instead of after the touch
/// slop, so scrollables under the chat head never steal its drag.
class _EagerPanGestureRecognizer extends PanGestureRecognizer {
  _EagerPanGestureRecognizer() : super(debugOwner: null);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}
