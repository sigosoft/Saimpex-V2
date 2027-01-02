import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/core/network/api_constants.dart';
import 'package:saimpex_v2/core/network/app_environment.dart';
import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {

  const dev = 'https://dev.saimpexenterprise.com';
  const live = 'https://api.saimpexenterprise.com';

  Future<Object?> Function() answer(String? name, [String? origin]) => () async => {
        'status': true,
        'data': {
          'app': AppEnvironment.app,
          'environment': name,
          'api_origin': origin,
          'version': 2,
        },
      };
  Future<Object?> offline() async => throw Exception('offline');

  /// A cold start of the app.
  Future<void> start(
    Future<Object?> Function() fetch, {
    String pinned = '',
    String fallback = 'dev',
    String previous = 'dev',
  }) async {
    AppEnvironment.reset();
    await AppEnvironment.init(
      fetch: fetch,
      pinned: pinned,
      fallback: fallback,
      previous: previous,
      wait: const Duration(milliseconds: 50),
    );
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(AppEnvironment.reset);

  Future<SessionStore> session() async {
    final store = SessionStore();
    await store.init();
    return store;
  }

  test('DEV to LIVE and back: URLs follow, each server keeps its own session', () async {
    // An install from before this feature, signed in on dev.
    SharedPreferences.setMockInitialValues({
      'auth_token': 'dev-token',
      'rated_order_ids': <String>['7'],
      'app_language': 'fr',
    });
    await start(answer('dev', dev));
    var store = await session();
    expect(store.token, 'dev-token');

    await start(answer('live', live));
    store = await session();
    expect(ApiConstants.baseUrl, '$live/api/');
    expect(ApiConstants.mediaUrl('a.jpg'), '$live/storage/a.jpg');
    expect(DioClient(store).dio.options.baseUrl, '$live/api/');
    expect(store.token, isNull, reason: 'the dev token must not reach live');
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('rated_order_ids'), isNull);
    expect(prefs.getString('app_language'), 'fr');
    await prefs.setString('auth_token', 'live-token');

    await start(answer('dev', dev));
    store = await session();
    expect(DioClient(store).dio.options.baseUrl, '$dev/api/');
    expect(store.token, 'dev-token');
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('rated_order_ids'), ['7']);

    await start(answer('live', live));
    expect((await session()).token, 'live-token');
  });

  test('a switch interrupted halfway is finished without losing a session', () async {
    SharedPreferences.setMockInitialValues({
      'env_data': 'dev',
      'env_pending': 'live',
      'env_stash_dev': jsonEncode({'auth_token': 'dev-token'}),
      'env_stash_live': jsonEncode({'auth_token': 'live-token'}),
    });
    await start(answer('live', live));
    expect((await session()).token, 'live-token');
    await start(answer('dev', dev));
    expect((await session()).token, 'dev-token');
  });

  test('offline with no saved answer uses the build default', () async {
    await start(offline, fallback: 'live');
    expect(AppEnvironment.origin, live);
  });

  test('offline after an answer keeps that answer', () async {
    await start(answer('live', live));
    await start(offline);
    expect(AppEnvironment.name, 'live');
  });

  test('when Admin clears the choice the build default returns', () async {
    await start(answer('live', live));
    await start(answer(null));
    expect(AppEnvironment.name, 'dev');
  });

  test('a host outside SAIMPEX or a bad answer is ignored', () async {
    await start(answer('live', live));
    for (final origin in [
      'https://evil.com',
      'http://dev.saimpexenterprise.com',
      'https://saimpexenterprise.com.evil.com',
      'https://dev.saimpexenterprise.com/api',
    ]) {
      await start(answer('dev', origin));
      expect(AppEnvironment.origin, live, reason: origin);
    }
    await start(() async => '<html>maintenance</html>');
    expect(AppEnvironment.origin, live);
  });

  test('a slow answer applies at the next start, not under a running app', () async {
    final slow = Completer<Object?>();
    await start(() => slow.future);
    expect(AppEnvironment.name, 'dev');
    slow.complete(await answer('live', live)());
    await pumpEventQueue();
    expect(AppEnvironment.name, 'dev');
    await start(offline);
    expect(AppEnvironment.name, 'live');
  });

  test('a pinned build never asks Admin', () async {
    var asked = false;
    await start(() async {
      asked = true;
      return answer('live', live)();
    }, pinned: 'dev');
    expect(AppEnvironment.origin, dev);
    expect(asked, isFalse);
  });

  test('a background isolate uses the server of the saved session', () async {
    await start(answer('live', live));
    AppEnvironment.reset();
    await AppEnvironment.loadForBackground();
    expect(AppEnvironment.origin, live);
  });

  test('the push token is dropped once after a switch, retried if it fails', () async {
    await start(answer('dev', dev));
    await start(answer('live', live));
    var deletes = 0;
    await AppEnvironment.resetPushTokenIfSwitched(() async => throw Exception('offline'));
    await AppEnvironment.resetPushTokenIfSwitched(() async => deletes++);
    await AppEnvironment.resetPushTokenIfSwitched(() async => deletes++);
    expect(deletes, 1);
  });

  test('an install from before this feature keeps its login on dev', () async {
    for (final pinned in ['', 'live']) {
      SharedPreferences.setMockInitialValues({'auth_token': 'old-token'});

      await start(offline, fallback: 'live', pinned: pinned);
      expect(AppEnvironment.name, 'live');
      expect((await session()).token, isNull);

      await start(answer('dev', dev), fallback: 'live');
      expect((await session()).token, 'old-token');
    }
  });

  test('before the updated app is first opened, background work uses the old server', () async {
    AppEnvironment.reset();
    expect(await AppEnvironment.loadForBackground(), isTrue);
    expect(AppEnvironment.origin, dev);
  });
}
