import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:get/get.dart' show Get, Inst, Trans;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import '../../utils/api_language.dart';
import '../network/api_constants.dart';
import '../network/api_exception.dart';
import '../network/api_message.dart';
import '../network/dio_client.dart';
import '../storage/session_store.dart';
import 'call_models.dart';

/// customer/calls/* (backend `docs/IN_APP_CALLS.md`).
class CallRepository {
  CallRepository(this._client);

  final DioClient _client;

  static CallRepository get instance {
    if (Get.isRegistered<CallRepository>()) return Get.find<CallRepository>();
    final session = Get.isRegistered<SessionStore>()
        ? Get.find<SessionStore>()
        : SessionStore();
    final dio = Get.isRegistered<DioClient>()
        ? Get.find<DioClient>()
        : Get.put(DioClient(session), permanent: true);
    return Get.put(CallRepository(dio), permanent: true);
  }

  Future<({CallInfo call, AgoraJoin agora})> initiate(int orderId) async {
    final data = await _post(ApiConstants.callInitiate, {
      'order_id': orderId,
      ...await deviceInfo(),
    });
    return _withToken(data);
  }

  Future<({CallInfo call, AgoraJoin agora})> accept(int callId) async {
    final data = await _post(
      ApiConstants.callAction(callId, 'accept'),
      await deviceInfo(),
    );
    return _withToken(data);
  }

  Future<CallInfo> reject(int callId, {bool busy = false}) async => _call(
    await _post(ApiConstants.callAction(callId, 'reject'), {
      if (busy) 'reason': 'busy',
    }),
  );

  /// [noAnswer]: the ring timer ran out (server records "missed").
  Future<CallInfo> cancel(int callId, {bool noAnswer = false}) async => _call(
    await _post(ApiConstants.callAction(callId, 'cancel'), {
      if (noAnswer) 'reason': 'no_answer',
    }),
  );

  /// [reason]: hangup, network or error.
  Future<CallInfo> end(
    int callId, {
    String reason = 'hangup',
    String? agoraError,
  }) async => _call(
    await _post(ApiConstants.callAction(callId, 'end'), {
      'reason': reason,
      'agora_error_code': ?agoraError,
    }),
  );

  Future<CallInfo> heartbeat(int callId) async =>
      _call(await _post(ApiConstants.callAction(callId, 'heartbeat'), {}));

  Future<CallInfo> show(int callId) async =>
      _call(await _get(ApiConstants.call(callId)));

  Future<String> refreshToken(int callId) async {
    final data = await _get(
      ApiConstants.callTokenRefresh,
      query: {'call_id': callId},
    );
    return _withToken(data).agora.token;
  }

  Future<void> saveVoipToken(String token) async {
    await _post(ApiConstants.callVoipToken, {'voip_token': token});
  }

  // ------------------------------------------------------------------

  ({CallInfo call, AgoraJoin agora}) _withToken(Map<String, dynamic> data) => (
    call: _call(data),
    agora: AgoraJoin.fromJson(
      Map<String, dynamic>.from((data['agora'] as Map?) ?? const {}),
    ),
  );

  CallInfo _call(Map<String, dynamic> data) => CallInfo.fromJson(
    Map<String, dynamic>.from((data['call'] as Map?) ?? const {}),
  );

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) =>
      _send(
        () => _client.dio.post(
          path,
          data: body,
          options: Options(contentType: Headers.jsonContentType),
        ),
      );

  Future<Map<String, dynamic>> _get(
    String path, {
    Map<String, dynamic>? query,
  }) => _send(() => _client.dio.get(path, queryParameters: query));

  Future<Map<String, dynamic>> _send(
    Future<Response<dynamic>> Function() request,
  ) async {
    final language = apiLanguageCode();
    try {
      final response = await request();
      final body = asJsonMap(response.data);
      if (body == null || body['status'] != true) {
        throw _refusal(body, language);
      }
      return asJsonMap(body['data']) ?? <String, dynamic>{};
    } on DioException catch (error) {
      final body = asJsonMap(error.response?.data);
      if (body != null && body['message'] != null) {
        throw _refusal(body, language);
      }
      final generic = ApiException.fromDio(error, language);
      throw CallApiException(generic.message, code: 'network');
    }
  }

  CallApiException _refusal(Map<String, dynamic>? body, String language) {
    final data = asJsonMap(body?['data']) ?? const <String, dynamic>{};
    final call = data['call'] is Map
        ? CallInfo.fromJson(Map<String, dynamic>.from(data['call'] as Map))
        : null;
    return CallApiException(
      resolveApiMessage(body?['message'], language, fallback: 'call_failed'.tr),
      code: '${data['code'] ?? ''}',
      call: call,
    );
  }

  /// platform, app_version, os_version and network type for the call log.
  static Future<Map<String, dynamic>> deviceInfo() async {
    String version = '';
    try {
      final info = await PackageInfo.fromPlatform();
      version = '${info.version}+${info.buildNumber}';
    } catch (_) {}
    return {
      'platform': Platform.isIOS ? 'ios' : 'android',
      'app_version': version,
      'os_version': Platform.operatingSystemVersion,
      'network': await _networkType(),
    };
  }

  static Future<String> _networkType() async {
    try {
      final types = await Connectivity().checkConnectivity();
      if (types.contains(ConnectivityResult.wifi)) return 'wifi';
      if (types.contains(ConnectivityResult.mobile)) return 'mobile';
      if (types.contains(ConnectivityResult.none)) return 'none';
      return types.isEmpty ? '' : types.first.name;
    } catch (_) {
      return '';
    }
  }
}
