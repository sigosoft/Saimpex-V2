import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Which SAIMPEX server this app talks to, chosen in Admin → Settings → App
/// environment and fixed for the life of the process.
///
/// Order at startup: the config API, then the last answer it gave, then the
/// build's own default. A build made with `--dart-define=SAIMPEX_ENV=…` is
/// pinned to that server and ignores Admin.
///
/// Each environment keeps its own saved session: a token (or password) from one
/// server is never sent to another.
class AppEnvironment {
  AppEnvironment._();

  static const app = 'customer';

  static const origins = <String, String>{
    'dev': 'https://dev.saimpexenterprise.com',
    'staging': 'https://staging.saimpexenterprise.com',
    'live': 'https://api.saimpexenterprise.com',
  };

  /// Pins the build to one server.
  static const _pinnedBuild = String.fromEnvironment('SAIMPEX_ENV');

  /// Used until Admin has chosen, or before the app has ever reached it.
  /// Store builds pass `--dart-define=SAIMPEX_DEFAULT_ENV=live`.
  static const _defaultBuild = String.fromEnvironment(
    'SAIMPEX_DEFAULT_ENV',
    defaultValue: 'dev',
  );

  /// The server of installs made before this feature. Their saved session
  /// belongs to it whatever this build's default is. Pass
  /// `--dart-define=SAIMPEX_PREVIOUS_ENV=live` if the phones being updated
  /// already used live.
  static const _previousBuild = String.fromEnvironment(
    'SAIMPEX_PREVIOUS_ENV',
    defaultValue: 'dev',
  );

  /// Always the live server, whichever environment the app then uses.
  static const _configUrl = String.fromEnvironment(
    'SAIMPEX_CONFIG_URL',
    defaultValue: 'https://api.saimpexenterprise.com/api/appConfig',
  );

  static const _cacheKey = 'env_remote_config';
  static const _dataKey = 'env_data';
  static const _originKey = 'env_origin';
  static const _pendingKey = 'env_pending';
  static const _stashPrefix = 'env_stash_';
  static const pushResetKey = 'env_push_reset';

  /// Preferences that belong to the phone, not to an account on a server.
  static const _deviceKeys = <String>{
    'app_language',
    'onboarding_seen',
    'delivery_title',
    'delivery_subtitle',
    'delivery_lat',
    'delivery_lng',
    'calls_over_uuids',
  };

  static String? _name;
  static String? _origin;

  static String get name => _name ?? _buildDefault(_pinned, _defaultBuild);
  static String get origin => _origin ?? origins[name]!;

  static String get _pinned => _pinnedBuild;

  static String _buildDefault(String pinned, String fallback) {
    final value = pinned.isNotEmpty ? pinned : fallback;
    if (!origins.containsKey(value)) {
      throw StateError("The server must be 'dev', 'staging' or 'live', got '$value'");
    }
    return value;
  }

  /// https, on a SAIMPEX host, nothing but the host. Tokens and passwords go
  /// to this address, so anything else is ignored.
  static bool isAllowedOrigin(String value) {
    return RegExp(
      r'^https://([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)*saimpexenterprise\.com$',
    ).hasMatch(value);
  }

  /// Call once, before anything reads the session or builds an HTTP client.
  static Future<void> init({
    Future<Object?> Function()? fetch,
    Duration wait = const Duration(seconds: 3),
    String? pinned,
    String fallback = _defaultBuild,
    String previous = _previousBuild,
  }) async {
    final pin = pinned ?? _pinned;
    final buildDefault = _buildDefault(pin, fallback);
    final before = _buildDefault('', previous);
    var name = buildDefault;
    var origin = origins[name]!;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (pin.isEmpty) {
        // A slow answer is still saved, for the next start. It never changes
        // the server under a running app.
        final request = _refresh(prefs, fetch ?? _fetch);
        await request.timeout(wait, onTimeout: () {});
        final chosen = _decode(prefs.getString(_cacheKey));
        if (chosen != null) {
          name = chosen.name;
          origin = chosen.origin;
        }
      }
      await _useDataOf(prefs, name, before);
      await prefs.setString(_originKey, origin);
    } catch (error) {
      // The saved session could not be moved: stay on the server it belongs to.
      debugPrint('App environment not applied: $error');
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getString(_pendingKey);
      if (pending != null) {
        // A half-finished switch could not be completed. Both sessions are
        // already stashed, so hold no credentials until the next start.
        for (final key in prefs.getKeys().where(_isAccountKey).toList()) {
          await prefs.remove(key);
        }
        name = pending;
        origin = origins[name]!;
      } else {
        name = prefs.getString(_dataKey) ?? before;
        origin = prefs.getString(_originKey) ?? origins[name]!;
      }
    }
    _name = name;
    _origin = origin;
  }

  /// For background isolates (pushes and call actions): the server the saved
  /// session belongs to, without asking the network. False when that cannot be
  /// told, and no token may be sent.
  static Future<bool> loadForBackground({String previous = _previousBuild}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      if (prefs.getString(_pendingKey) != null) return false;
      final name = prefs.getString(_dataKey) ?? previous;
      final origin = prefs.getString(_originKey) ?? origins[name];
      if (!origins.containsKey(name) || origin == null) return false;
      if (!isAllowedOrigin(origin)) return false;
      _name = name;
      _origin = origin;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// After a switch, drops the push token so the previous server can no longer
  /// reach this phone. Retried at the next start if it fails.
  static Future<void> resetPushTokenIfSwitched(
    Future<void> Function() deleteToken,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(pushResetKey) != true) return;
      await deleteToken().timeout(const Duration(seconds: 5));
      await prefs.remove(pushResetKey);
    } catch (error) {
      debugPrint('Push token not reset: $error');
    }
  }

  @visibleForTesting
  static void reset() {
    _name = null;
    _origin = null;
  }

  static Future<Object?> _fetch() async {
    final response = await Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: const {'Accept': 'application/json'},
      ),
    ).get<Object?>(_configUrl, queryParameters: {'app': app});
    return response.data;
  }

  /// Saves the server's answer. A failure or a bad answer keeps the last one.
  static Future<void> _refresh(
    SharedPreferences prefs,
    Future<Object?> Function() fetch,
  ) async {
    try {
      final body = await fetch();
      if (body is! Map || body['status'] != true) return;
      final data = body['data'];
      if (data is! Map || data['app'] != app) return;
      final name = data['environment'];
      if (name == null) {
        // Admin has chosen nothing: back to the build default.
        await prefs.remove(_cacheKey);
        return;
      }
      final origin = data['api_origin'];
      if (!origins.containsKey(name) || origin is! String) return;
      if (!isAllowedOrigin(origin)) return;
      await prefs.setString(
        _cacheKey,
        jsonEncode({'environment': name, 'origin': origin, 'version': data['version']}),
      );
    } catch (error) {
      debugPrint('App configuration not fetched: $error');
    }
  }

  static ({String name, String origin})? _decode(String? raw) {
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map;
      final name = map['environment'] as String;
      final origin = map['origin'] as String;
      if (!origins.containsKey(name) || !isAllowedOrigin(origin)) return null;
      return (name: name, origin: origin);
    } catch (_) {
      return null;
    }
  }

  static bool _isAccountKey(String key) =>
      !key.startsWith('env_') && !_deviceKeys.contains(key);

  /// Puts the current environment's saved data away and brings back [target]'s.
  /// Safe to repeat if the app is killed halfway.
  static Future<void> _useDataOf(
    SharedPreferences prefs,
    String target,
    String before,
  ) async {
    final pending = prefs.getString(_pendingKey);
    if (pending != null) {
      await _swap(prefs, pending);
    }

    // Data saved before this feature belongs to the previous build's server.
    final current = prefs.getString(_dataKey) ?? before;
    if (current == target) {
      await prefs.setString(_dataKey, current);
      return;
    }

    await prefs.setString(
      '$_stashPrefix$current',
      jsonEncode({
        for (final key in prefs.getKeys().where(_isAccountKey)) key: prefs.get(key),
      }),
    );
    await prefs.setString(_pendingKey, target);
    await _swap(prefs, target);
  }

  static Future<void> _swap(
    SharedPreferences prefs,
    String target,
  ) async {
    for (final key in prefs.getKeys().where(_isAccountKey).toList()) {
      await prefs.remove(key);
    }
    final raw = prefs.getString('$_stashPrefix$target');
    final saved = raw == null ? const {} : jsonDecode(raw) as Map;
    for (final entry in saved.entries) {
      final key = entry.key as String;
      final value = entry.value;
      if (value is bool) {
        await prefs.setBool(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is double) {
        await prefs.setDouble(key, value);
      } else if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List) {
        await prefs.setStringList(key, value.cast<String>());
      }
    }
    await prefs.remove(_originKey);
    await prefs.setString(_dataKey, target);
    await prefs.setBool(pushResetKey, true);
    await prefs.remove(_pendingKey);
  }
}
