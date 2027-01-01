import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/update/app_update.dart';
import '../views/update_required_screen.dart';

/// App-level cover for a forced update. While [AppUpdate.forcedLink] is set
/// the Update screen sits above every page, so no screen, push tap or deep
/// link can be used. Also rechecks the version when the app comes back from
/// the background.
class ForceUpdateGuard extends StatefulWidget {
  final Widget child;

  const ForceUpdateGuard({super.key, required this.child});

  @override
  State<ForceUpdateGuard> createState() => _ForceUpdateGuardState();
}

class _ForceUpdateGuardState extends State<ForceUpdateGuard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) AppUpdate.checkOnResume();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final link = AppUpdate.forcedLink.value;
      return Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (link != null)
            Positioned.fill(
              child: UpdateRequiredScreen(force: true, storeLink: link),
            ),
        ],
      );
    });
  }
}
