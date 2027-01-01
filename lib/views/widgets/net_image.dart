import 'package:flutter/material.dart';

/// A network photo that never leaves a blank white box: a soft shimmer shows
/// while it loads, it fades in when ready, and a default placeholder shows if
/// it cannot be loaded. A failed load is retried a couple of times (a cold
/// start often fails the first request before the network is ready), so the
/// image comes in by itself instead of staying empty until the app restarts.
class NetImage extends StatefulWidget {
  const NetImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.fallbackIcon = Icons.restaurant_rounded,
    this.iconSize,
    this.showFallback = true,
    this.showLoading = true,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// The default picture when the image cannot be loaded.
  final IconData fallbackIcon;
  final double? iconSize;

  /// false: show nothing (an empty box) when it cannot be loaded, for banners
  /// that should simply disappear.
  final bool showFallback;

  /// false: show nothing while it loads (no shimmer, no grey base), for banners
  /// that should just appear when ready.
  final bool showLoading;

  @override
  State<NetImage> createState() => _NetImageState();
}

class _NetImageState extends State<NetImage>
    with SingleTickerProviderStateMixin {
  static const int _maxRetries = 2;
  static const Color _base = Color(0xFFF3EFEA);
  static const Color _glow = Color(0xFFFBF8F4);

  // Only photos that show the loading shimmer need it. Kept nullable so that
  // dispose() never creates it: that throws and leaves the closing page half
  // removed.
  AnimationController? _shimmerController;
  AnimationController get _shimmer =>
      _shimmerController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..repeat();

  int _attempt = 0;
  bool _retryScheduled = false;

  @override
  void didUpdateWidget(covariant NetImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) {
      _attempt = 0;
      _retryScheduled = false;
    }
  }

  @override
  void dispose() {
    _shimmerController?.dispose();
    super.dispose();
  }

  void _scheduleRetry() {
    if (_retryScheduled || _attempt >= _maxRetries) return;
    _retryScheduled = true;
    Future.delayed(Duration(seconds: 2 + _attempt * 2), () {
      if (!mounted) return;
      setState(() {
        _attempt++;
        _retryScheduled = false;
      });
    });
  }

  Widget _box({Widget? child}) =>
      SizedBox(width: widget.width, height: widget.height, child: child);

  Widget _loading() => !widget.showLoading
      ? _box()
      : _box(
          child: AnimatedBuilder(
            animation: _shimmer,
            builder: (context, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-1.0 + 2.0 * _shimmer.value, -0.3),
                  end: Alignment(1.0 + 2.0 * _shimmer.value, 0.3),
                  colors: const [_base, _glow, _base],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );

  Widget _failed() {
    if (!widget.showFallback) return _box();
    return _box(
      child: ColoredBox(
        color: _base,
        child: Center(
          child: Icon(
            widget.fallbackIcon,
            color: const Color(0xFFC4B8B0),
            size: widget.iconSize ?? _autoIconSize(),
          ),
        ),
      ),
    );
  }

  double _autoIconSize() {
    final sides = [
      widget.width,
      widget.height,
    ].whereType<double>().where((v) => v.isFinite && v > 0);
    if (sides.isEmpty) return 32;
    final side = sides.reduce((a, b) => a < b ? a : b);
    return (side * 0.4).clamp(14.0, 40.0);
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.url.trim();
    if (url.isEmpty) return _failed();
    return Image.network(
      url,
      key: ValueKey('$url#$_attempt'),
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        // Shimmer until the first frame, then a short fade-in.
        return Stack(
          fit: StackFit.passthrough,
          children: [
            // Keep the beige base behind the photo while it fades in, so the
            // white card never shows through for a moment.
            Positioned.fill(
              child: frame == null
                  ? _loading()
                  : (widget.showLoading
                        ? const ColoredBox(color: _base)
                        : const SizedBox.shrink()),
            ),
            AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              child: child,
            ),
          ],
        );
      },
      errorBuilder: (context, error, stackTrace) {
        _scheduleRetry();
        // While a retry is pending the shimmer keeps showing, so the box
        // is never blank; the default picture appears once retries are used.
        return _attempt < _maxRetries ? _loading() : _failed();
      },
    );
  }
}

/// A plain shimmering box, for a spot whose content has not arrived yet (for
/// example the Home banner while the Home data loads).
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({super.key, this.width, this.height});

  final double? width;
  final double? height;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: widget.height,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(-1.0 + 2.0 * _c.value, -0.3),
            end: Alignment(1.0 + 2.0 * _c.value, 0.3),
            colors: const [
              Color(0xFFF3EFEA),
              Color(0xFFFBF8F4),
              Color(0xFFF3EFEA),
            ],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}
