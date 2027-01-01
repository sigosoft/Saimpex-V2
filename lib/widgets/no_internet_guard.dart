import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter/services.dart';

/// Shows [child] when online; otherwise the offline screen overlay.
class NoInternetGuard extends StatefulWidget {
  final Widget child;

  const NoInternetGuard({super.key, required this.child});

  @override
  State<NoInternetGuard> createState() => _NoInternetGuardState();
}

class _NoInternetGuardState extends State<NoInternetGuard> {
  late final StreamSubscription<List<ConnectivityResult>> _subscription;
  bool _hasInternet = true;
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _subscription = Connectivity().onConnectivityChanged.listen(_updateStatus);
    _checkInitial();
  }

  Future<void> _checkInitial() async {
    try {
      final results = await Connectivity().checkConnectivity();
      if (!mounted) return;
      _updateStatus(results);
    } catch (_) {
      // Keep current UI if connectivity check fails.
    } finally {
      if (mounted) setState(() => _checked = true);
    }
  }

  /// Try Again: look at the connection now. When it is back the screen goes
  /// away on its own; otherwise it stays.
  Future<void> _recheck() async {
    try {
      _updateStatus(await Connectivity().checkConnectivity());
    } catch (_) {
      // Stay on the offline screen if the check itself fails.
    }
  }

  void _updateStatus(List<ConnectivityResult> results) {
    final online = results.any((r) => r != ConnectivityResult.none);
    if (_hasInternet == online) return;
    if (!mounted) return;
    setState(() => _hasInternet = online);
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_checked && !_hasInternet)
          Positioned.fill(child: NoInternetScreen(onRetry: _recheck)),
      ],
    );
  }
}

/// Offline screen, laid out like the Delivery app's: illustration, title,
/// grey message, and a full-width Try Again button at the bottom.
/// System fonts only: GoogleFonts would try to download when offline.
class NoInternetScreen extends StatefulWidget {
  const NoInternetScreen({super.key, required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<NoInternetScreen> createState() => _NoInternetScreenState();
}

class _NoInternetScreenState extends State<NoInternetScreen> {
  static const _bg = Color(0xFFFFFFFF);
  static const _primary = Color(0xFFFF5216);
  bool _checking = false;

  Future<void> _retry() async {
    if (_checking) return;
    setState(() => _checking = true);
    await widget.onRetry();
    // Short pause so the tap is visibly answered when still offline.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: _bg,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: _bg,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _bg,
        body: Padding(
          padding: const EdgeInsets.only(left: 15, right: 15, bottom: 50),
          child: Stack(
            children: [
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Center(
                    child: Image.asset(
                      'lib/assets/images/no_internet.png',
                      height: 180,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.wifi_off_rounded,
                        size: 120,
                        color: Color(0xFF9AA0A6),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'core_offline_title'.tr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'core_offline_message'.tr,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 40),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _checking ? null : _retry,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primary,
                        disabledBackgroundColor: _primary.withValues(
                          alpha: 0.6,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _checking
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              'core_offline_retry'.tr,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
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
    );
  }
}
