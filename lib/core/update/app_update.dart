import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../views/server_down_screen.dart';
import '../../views/update_required_screen.dart';
import '../network/api_constants.dart';
import '../network/api_message.dart';
import '../network/dio_client.dart';

/// Checks the app version against Admin → App versions (`customer/settings`:
/// `play_store_version` / `app_store_version`, `…_update` = force, `…_link`).
/// A newer version shows the Update screen; a forced one can't be skipped.
class AppUpdate {
  AppUpdate._();

  static bool _shown = false;
  static bool _downShown = false;
  static DateTime? _lastResumeCheck;

  /// Store link while a forced update is on, null otherwise. The app-level
  /// [ForceUpdateGuard] covers every page with the Update screen while this
  /// is set, so no screen or deep link can skip it.
  static final forcedLink = Rxn<String>();

  /// Locks the whole app on the Update screen (forced update).
  static void _lock(String link) {
    final first = forcedLink.value == null;
    forcedLink.value = link;
    // First time: drop the page stack too, so Back can't reach old pages.
    if (first) {
      Get.offAll(() => UpdateRequiredScreen(force: true, storeLink: link));
    }
  }

  static Future<Map<String, dynamic>?> _settings() async {
    final response = await Get.find<DioClient>().dio.get(
      ApiConstants.appSettings,
    );
    final data = asJsonMap(asJsonMap(response.data)?['data']);
    final list = data?['settings'];
    return list is List && list.isNotEmpty ? asJsonMap(list.first) : null;
  }

  static String get _platform => Platform.isIOS ? 'ios' : 'android';

  /// True while Admin has maintenance on for this platform, or the server
  /// can't be reached with a 5xx answer.
  static Future<bool> isServerDown() async {
    try {
      final settings = await _settings();
      return '${settings?['maintenance_$_platform'] ?? 0}' == '1';
    } on DioException catch (error) {
      return (error.response?.statusCode ?? 0) >= 500;
    } catch (_) {
      return false;
    }
  }

  /// Shows "We'll be right back" once at a time (Admin maintenance or a 503).
  static void showServerDown([String reason = '']) {
    if (_downShown) return;
    _downShown = true;
    Get.to(() => ServerDownScreen(reason: reason))?.whenComplete(() {
      _downShown = false;
    });
  }

  /// Opens the Update screen when Admin lists a newer version. [manual] is
  /// Account → "Check for update": it checks again even after the screen was
  /// shown once. True when the Update (or Server Down) screen opened.
  static Future<bool> check({bool manual = false}) async {
    if ((_shown && !manual) || kIsWeb || !Get.isRegistered<DioClient>()) {
      return false;
    }
    try {
      final settings = await _settings();
      if (settings == null) return false;
      if ('${settings['maintenance_$_platform'] ?? 0}' == '1') {
        showServerDown('${settings['maintenance_reason_$_platform'] ?? ''}');
        return true;
      }
      final prefix = Platform.isIOS ? 'app_store' : 'play_store';
      final latest = '${settings['${prefix}_version'] ?? ''}'.trim();
      final force = '${settings['${prefix}_update'] ?? 0}' == '1';
      final link = '${settings['${prefix}_link'] ?? ''}'.trim();
      final current = (await PackageInfo.fromPlatform()).version;
      if (latest.isEmpty || !isNewer(latest, current)) return false;
      _shown = true;
      if (force) {
        _lock(link);
      } else {
        Get.to(() => UpdateRequiredScreen(force: false, storeLink: link));
      }
      return true;
    } catch (error) {
      debugPrint('Update check skipped: $error');
      return false;
    }
  }

  /// The app came back to the foreground: look again, so a force update
  /// switched on while it sat in the background blocks it at once. Looks at
  /// Admin's settings at most every 15 seconds, and only acts on a forced
  /// update or maintenance (an optional update was already offered once).
  static Future<void> checkOnResume() async {
    if (kIsWeb || !Get.isRegistered<DioClient>()) return;
    if (forcedLink.value != null) return;
    final now = DateTime.now();
    final last = _lastResumeCheck;
    if (last != null && now.difference(last) < const Duration(seconds: 15)) {
      return;
    }
    _lastResumeCheck = now;
    try {
      final settings = await _settings();
      if (settings == null) return;
      if ('${settings['maintenance_$_platform'] ?? 0}' == '1') {
        showServerDown('${settings['maintenance_reason_$_platform'] ?? ''}');
        return;
      }
      final prefix = Platform.isIOS ? 'app_store' : 'play_store';
      final latest = '${settings['${prefix}_version'] ?? ''}'.trim();
      final force = '${settings['${prefix}_update'] ?? 0}' == '1';
      final link = '${settings['${prefix}_link'] ?? ''}'.trim();
      final current = (await PackageInfo.fromPlatform()).version;
      if (force && latest.isNotEmpty && isNewer(latest, current)) _lock(link);
    } catch (error) {
      debugPrint('Resume update check skipped: $error');
    }
  }

  /// Manual check from Profile. Returns true when the Update screen was
  /// shown, false when the app is up to date, null when the check failed.
  static Future<bool?> checkManually() async {
    if (kIsWeb || !Get.isRegistered<DioClient>()) return null;
    try {
      final settings = await _settings();
      if (settings == null) return null;
      final prefix = Platform.isIOS ? 'app_store' : 'play_store';
      final latest = '${settings['${prefix}_version'] ?? ''}'.trim();
      final force = '${settings['${prefix}_update'] ?? 0}' == '1';
      final link = '${settings['${prefix}_link'] ?? ''}'.trim();
      final current = (await PackageInfo.fromPlatform()).version;
      if (latest.isEmpty || !isNewer(latest, current)) return false;
      if (force) {
        _lock(link);
      } else {
        Get.to(() => UpdateRequiredScreen(force: false, storeLink: link));
      }
      return true;
    } catch (error) {
      debugPrint('Manual update check failed: $error');
      return null;
    }
  }

  /// True when [latest] (e.g. "2.1") is higher than [current] (e.g. "2.0.3").
  static bool isNewer(String latest, String current) {
    List<int> parts(String v) =>
        v.split(RegExp(r'[.+-]')).map((p) => int.tryParse(p) ?? 0).toList();
    final a = parts(latest);
    final b = parts(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}
