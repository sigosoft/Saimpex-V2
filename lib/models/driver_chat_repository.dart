import 'package:dio/dio.dart';
import 'package:get/get.dart' show Get, Inst, Trans;

import '../core/network/api_constants.dart';
import '../core/network/api_exception.dart';
import '../core/network/api_message.dart';
import '../core/network/dio_client.dart';
import '../core/storage/session_store.dart';

/// Chat with the order's driver (backend DriverChatController, 18 Dec):
/// one thread per order, text and photos, the same thread the driver sees in
/// the delivery app. `with=driver` from the customer's side.
class DriverChatRepository {
  DriverChatRepository(this._client);

  final DioClient _client;

  static DriverChatRepository get instance {
    if (Get.isRegistered<DriverChatRepository>()) {
      return Get.find<DriverChatRepository>();
    }
    final session = Get.isRegistered<SessionStore>()
        ? Get.find<SessionStore>()
        : SessionStore();
    final dio = Get.isRegistered<DioClient>()
        ? Get.find<DioClient>()
        : Get.put(DioClient(session), permanent: true);
    return Get.put(DriverChatRepository(dio), permanent: true);
  }

  /// The thread, oldest first; opening it marks the driver's messages read.
  /// Keys: `messages` (id, from, text, image_url, read, at), `with_name`,
  /// `can_send`, `order_code`.
  Future<Map<String, dynamic>> thread(int orderId, String language) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.orderChat,
        queryParameters: {'order_id': orderId, 'with': 'driver'},
      ),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// Sends text, or a photo (camera or gallery). Returns the sent message.
  Future<Map<String, dynamic>?> send(
    int orderId,
    String language, {
    String? text,
    String? imagePath,
  }) async {
    final envelope = await _send(
      () async => _client.dio.post(
        ApiConstants.orderChatSend,
        data: FormData.fromMap({
          'order_id': orderId,
          'with': 'driver',
          if (text != null && text.trim().isNotEmpty) 'message': text.trim(),
          if (imagePath != null)
            'image': await MultipartFile.fromFile(
              imagePath,
              filename: imagePath.split(RegExp(r'[/\\]')).last,
            ),
        }),
      ),
      language,
    );
    return asJsonMap((asJsonMap(envelope.data) ?? {})['message']);
  }

  Future<ApiEnvelope> _send(
    Future<Response<dynamic>> Function() call,
    String language,
  ) async {
    try {
      final response = await call();
      try {
        return ApiEnvelope.parse(
          response.data,
          language,
          statusCode: response.statusCode,
        );
      } on FormatException catch (error) {
        throw ApiException(
          error.message.isEmpty ? 'core_request_failed'.tr : error.message,
          statusCode: response.statusCode,
        );
      }
    } on DioException catch (error) {
      throw ApiException.fromDio(error, language);
    }
  }
}
