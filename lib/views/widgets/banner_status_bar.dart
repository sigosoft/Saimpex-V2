import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Status bar of a page that starts with a dark banner: white icons over the
/// banner, dark ones once the page is scrolled and its light background is
/// under them (white on cream could not be read).
class BannerStatusBar extends StatefulWidget {
  const BannerStatusBar({super.key, this.threshold = 120, required this.child});

  /// Scrolled distance at which the banner has left the status bar.
  final double threshold;
  final Widget child;

  @override
  State<BannerStatusBar> createState() => _BannerStatusBarState();
}

class _BannerStatusBarState extends State<BannerStatusBar> {
  bool _past = false;

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical || notification.depth != 0) {
      return false;
    }
    final past = notification.metrics.pixels > widget.threshold;
    if (past != _past) setState(() => _past = past);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: _past ? Brightness.dark : Brightness.light,
        statusBarBrightness: _past ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: const Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.child,
      ),
    );
  }
}
