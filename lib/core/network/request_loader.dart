import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// A full-screen spinner shown while a POST that *does* something (save, pay,
/// cancel, submit...) is in flight, so the customer sees it was taken and can't
/// tap twice. Counted, so overlapping requests share one spinner; shown only
/// after [_delay] so quick answers don't flash it.
///
/// POSTs that only load or search (home hubs, lists, search, quotes) and
/// background ones (location, chat, call signalling, quantity steppers) are
/// skipped: their screens have their own skeletons, and a blocking spinner
/// there would be worse than none. A request can force it either way with
/// `extra: {RequestLoader.extraKey: true | false}`.
class RequestLoader {
  RequestLoader._();

  /// Request `extra` key: true forces the spinner, false suppresses it.
  static const extraKey = 'show_loader';

  static const _delay = Duration(milliseconds: 250);
  static const _flag = '_request_loader_active';

  /// Paths of POSTs that read, search or run in the background.
  static final _skip = RegExp(
    'home|search|items|categories|pharmacies|stores|quote|preview|'
    'alternatives|location|language|favourites|notifications|'
    'image-recognition|barcode|chat|call|guestsession|'
    'delivery.?availability|summary|maporder|cart/.*update',
    caseSensitive: false,
  );

  static int _active = 0;
  static Timer? _timer;
  static OverlayEntry? _entry;

  /// Whether [options] is a POST that should show the spinner.
  static bool shouldShow(RequestOptions options, {required bool isOwnApi}) {
    final forced = options.extra[extraKey];
    if (forced is bool) return forced;
    if (!isOwnApi) return false;
    if (options.method.toUpperCase() != 'POST') return false;
    return !_skip.hasMatch(options.path);
  }

  /// Starts the spinner for [options]; a request already counted (a retry of
  /// the same request) is not counted twice.
  static void begin(RequestOptions options) {
    if (options.extra[_flag] == true) return;
    options.extra[_flag] = true;
    _active++;
    if (_active == 1) _timer = Timer(_delay, _show);
  }

  /// Ends the spinner for [options], if it was counted.
  static void end(RequestOptions options) {
    if (options.extra[_flag] != true) return;
    options.extra[_flag] = false;
    if (_active > 0) _active--;
    if (_active == 0) _hide();
  }

  static void _show() {
    if (_active == 0 || _entry != null) return;
    // The app navigator's own overlay: above every route, and not part of any
    // one of them, so it can't pop or cover a route by accident.
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) return;
    _entry = OverlayEntry(
      builder: (_) => PopScope(
        canPop: false,
        child: Stack(
          children: [
            const ModalBarrier(dismissible: false, color: Color(0x33000000)),
            Center(
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.all(18),
                child: const CircularProgressIndicator(
                  strokeWidth: 3,
                  color: Color(0xFFFF5216),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    overlay.insert(_entry!);
  }

  static void _hide() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}
