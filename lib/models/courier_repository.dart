import 'package:dio/dio.dart';
import 'package:get/get.dart' show Trans;

import '../core/network/api_constants.dart';
import '../core/network/api_exception.dart';
import '../core/network/api_message.dart';
import '../core/network/dio_client.dart';
import '../utils/currency.dart';
import 'order_repository.dart';

/// Courier vertical: delivery quote and booking.
class CourierRepository {
  CourierRepository(this._client);

  final DioClient _client;

  /// Price and distance for a route. No login needed. Standard when [isExpress] is false.
  Future<({double deliveryFee, double distanceKm, bool isExpress})> quote({
    required CourierStop pickup,
    required CourierStop dropoff,
    required bool isExpress,
    required String language,
    String packageSize = '',
    String packageDescription = '',
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.courierQuote,
        data: {
          'package_size': packageSize,
          'package_description': packageDescription,
          'is_express': isExpress,
          'pickup': pickup.toJson(),
          'dropoff': dropoff.toJson(),
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    return (
      deliveryFee: _asDouble(data['delivery_fee']),
      distanceKm: _asDouble(data['distance_km']),
      isExpress: data['is_express'] == true || data['is_express'] == 1,
    );
  }

  /// Offer banners Admin set for Courier or Express (GET courier/sliders,
  /// #164): their image URLs, in Admin's order.
  Future<List<String>> sliders({
    required bool isExpress,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.courierSliders,
        queryParameters: {if (isExpress) 'express': 1},
      ),
      language,
    );
    final data = asJsonMap(envelope.data);
    final raw = data?['sliders'];
    if (raw is! List) return const [];
    return [
      for (final row in raw.map(asJsonMap).whereType<Map<String, dynamic>>())
        if ('${row['status'] ?? 1}' == '1')
          ApiConstants.mediaUrl(
                '${row['image_url'] ?? row['image'] ?? ''}'.trim(),
              ) ??
              '',
    ].where((url) => url.isNotEmpty).toList();
  }

  /// Books a courier delivery. Needs a session. Returns the server message,
  /// the order id, and for online payment the Masrvi `payment_url`.
  Future<({String message, int? orderId, String? paymentUrl})> create({
    required CourierStop pickup,
    required CourierStop dropoff,
    required bool isExpress,
    required String paymentType,
    required String language,
    String packageSize = '',
    String packageDescription = '',
    // ISO 8601 with offset, inside GET preorder/window (#184); null = now.
    String? scheduledFor,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.courierCreate,
        data: {
          if (scheduledFor != null)
            'scheduled_for': OrderRepository.scheduledForValue(scheduledFor),
          'package_size': packageSize,
          'package_description': packageDescription,
          'is_express': isExpress,
          'payment_type': paymentType,
          'pickup': pickup.toJson(),
          'dropoff': dropoff.toJson(),
          'scheduled_for': ?scheduledFor,
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final id = data['order_id'] ?? data['id'];
    final url = '${data['payment_url'] ?? ''}'.trim();
    return (
      message: envelope.message,
      orderId: id is num ? id.toInt() : int.tryParse('$id'),
      paymentUrl: url.isEmpty || url == 'null' ? null : url,
    );
  }

  /// Active courier cities and, with GPS, the detected one (§6.63).
  Future<({List<CourierCity> cities, int? detectedCityId})> cities({
    required String language,
    double? latitude,
    double? longitude,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.courierCities,
        queryParameters: {
          if (latitude != null && longitude != null) ...{
            'latitude': latitude,
            'longitude': longitude,
          },
        },
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final raw = data['cities'] is List ? data['cities'] as List : const [];
    return (
      cities: raw
          .map((entry) => asJsonMap(entry))
          .whereType<Map<String, dynamic>>()
          .map(CourierCity.fromJson)
          .toList(),
      detectedCityId: _asInt(data['detected_city_id']),
    );
  }

  /// Distance and both vehicles' prices with the city's rules (§6.63).
  Future<CourierCityQuote> cityQuote({
    required int cityId,
    required CourierStop pickup,
    required CourierStop dropoff,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.courierQuote,
        data: {
          'city_id': cityId,
          'is_express': false,
          'pickup': pickup.toJson(),
          'dropoff': dropoff.toJson(),
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final vehicles = asJsonMap(data['vehicles']) ?? <String, dynamic>{};
    double? total(String vehicle) {
      final line = asJsonMap(vehicles[vehicle]);
      if (line == null || line['priced'] == false) return null;
      final value = double.tryParse('${line['total'] ?? line['price'] ?? ''}');
      return value;
    }

    return CourierCityQuote(
      distanceKm: _asDouble(data['distance_km']),
      motoTotal: total('moto'),
      carTotal: total('car'),
    );
  }

  /// Logs a pending_call order before the app dials the dispatcher (§6.63).
  /// The server reuses the customer's order from the last few minutes.
  Future<({int? orderId, String? orderCode, String? dispatcherPhone})>
  callOrder({
    required int cityId,
    required String vehicleType,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.courierCallOrder,
        data: {'city_id': cityId, 'vehicle_type': vehicleType},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final phone = '${data['dispatcher_phone'] ?? ''}'.trim();
    return (
      orderId: _asInt(data['order_id']),
      orderCode: data['order_code']?.toString(),
      dispatcherPhone: phone.isEmpty || phone == 'null' ? null : phone,
    );
  }

  /// Places a map order, priced on the server, paid in cash (§6.63).
  Future<({int? orderId, String? orderCode, double? total})> mapOrder({
    required int cityId,
    required String vehicleType,
    required CourierStop pickup,
    required CourierStop dropoff,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.courierMapOrder,
        data: {
          'city_id': cityId,
          'vehicle_type': vehicleType,
          'pickup': pickup.toJson(),
          'dropoff': dropoff.toJson(),
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    return (
      orderId: _asInt(data['order_id']),
      orderCode: data['order_code']?.toString(),
      total: double.tryParse('${data['total'] ?? ''}'),
    );
  }

  /// The customer's courier orders, newest first, one page at a time.
  Future<({List<Map<String, dynamic>> orders, int currentPage, int lastPage})>
  fetchOrders({required String language, int page = 1, int limit = 20}) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.courierOrders,
        queryParameters: {'page': page, 'limit': limit},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final raw = data['data'] is List ? data['data'] as List : const [];
    final orders = raw
        .map((entry) => asJsonMap(entry))
        .whereType<Map<String, dynamic>>()
        .map(_courierOrder)
        .toList();
    return (
      orders: orders,
      currentPage: _asInt(data['current_page']) ?? page,
      lastPage: _asInt(data['last_page']) ?? page,
    );
  }

  Map<String, dynamic> _courierOrder(Map<String, dynamic> item) {
    final status = _asInt(item['status']) ?? 0;
    final code = item['order_code']?.toString().trim() ?? '';
    // City-dispatched orders (§6.63) say where they are in the dispatch
    // flow until the driver reaches the pickup; from then on (status 6+) the
    // order status is more precise ("On the way" while dispatch_status still
    // says picked_up). Older orders keep the backend status labels.
    final source = item['order_source']?.toString();
    final dispatch = item['dispatch_status']?.toString() ?? '';
    final byDispatcher = source == 'direct_call' || source == 'map';
    final directCall = source == 'direct_call';
    final inDispatch = byDispatcher && dispatch.isNotEmpty && status < 6;
    return {
      'orderId': code.isEmpty ? '${item['order_id'] ?? ''}' : code,
      'numericOrderId': _asInt(item['order_id']),
      // Order status codes 1–10 used by the backend order lists.
      'statusText': inDispatch
          ? 'cd_status_$dispatch'.tr
          : status >= 1 && status <= 10
          ? 'core_status_$status'.tr
          : '',
      'isCancelled': status == 10,
      'isDelivered': status == 9,
      'isExpress': item['is_express'] == true || item['is_express'] == 1,
      // A phone order has no price until the dispatcher sets it: say so instead of "0 MRU".
      'total': directCall && _asDouble(item['total']) <= 0
          ? 'cd_price_by_phone'.tr
          : mruMoney(_asDouble(item['total'])),
      // Card title for a phone order whose drop-off is not entered yet.
      'cardTitle':
          directCall &&
              (item['dropoff_address']?.toString().trim() ?? '').isEmpty
          ? 'cd_order_by_phone'.tr
          : null,
      'pickupAddress':
          item['pickup_address']?.toString() ??
          (directCall ? 'cd_address_by_phone'.tr : ''),
      'dropoffAddress':
          item['dropoff_address']?.toString() ??
          (directCall ? 'cd_address_by_phone'.tr : ''),
    };
  }

  int? _asInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('${value ?? ''}');

  double _asDouble(dynamic value) => double.tryParse('${value ?? ''}') ?? 0;

  Future<ApiEnvelope> _send(
    Future<Response<dynamic>> Function() call,
    String language,
  ) async {
    try {
      final response = await call();
      return ApiEnvelope.parse(
        response.data,
        language,
        statusCode: response.statusCode,
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error, language);
    }
  }
}

/// A city with its own courier dispatcher (§6.63).
class CourierCity {
  const CourierCity({
    required this.id,
    required this.englishName,
    required this.frenchName,
    required this.arabicName,
    this.latitude,
    this.longitude,
    this.dispatcherPhone,
    this.serviceRadiusKm,
    this.serviceArea = const [],
  });

  factory CourierCity.fromJson(Map<String, dynamic> json) {
    double? number(dynamic value) => double.tryParse('${value ?? ''}');
    final english = json['english_name']?.toString() ?? '';
    final phone = json['dispatcher_phone']?.toString().trim() ?? '';
    final area = json['service_area'] is List
        ? (json['service_area'] as List)
              .whereType<List>()
              .where((point) => point.length >= 2)
              .map((point) => (number(point[0]) ?? 0, number(point[1]) ?? 0))
              .toList()
        : <(double, double)>[];
    return CourierCity(
      id: int.tryParse('${json['id']}') ?? 0,
      englishName: english,
      frenchName: json['french_name']?.toString() ?? english,
      arabicName: json['arabic_name']?.toString() ?? english,
      latitude: number(json['latitude']),
      longitude: number(json['longitude']),
      dispatcherPhone: phone.isEmpty || phone == 'null' ? null : phone,
      serviceRadiusKm: number(json['service_radius_km']),
      serviceArea: area,
    );
  }

  final int id;
  final String englishName;
  final String frenchName;
  final String arabicName;
  final double? latitude;
  final double? longitude;
  final String? dispatcherPhone;
  final double? serviceRadiusKm;
  final List<(double, double)> serviceArea;

  String nameFor(String languageCode) => switch (languageCode) {
    'fr' => frenchName.isEmpty ? englishName : frenchName,
    'ar' => arabicName.isEmpty ? englishName : arabicName,
    _ => englishName,
  };
}

/// Route distance and the two vehicles' totals; null total = no price.
class CourierCityQuote {
  const CourierCityQuote({
    required this.distanceKm,
    required this.motoTotal,
    required this.carTotal,
  });

  final double distanceKm;
  final double? motoTotal;
  final double? carTotal;
}

/// A pickup or drop-off point as the courier API expects it.
class CourierStop {
  const CourierStop({
    required this.address,
    required this.latitude,
    required this.longitude,
    this.contactName,
    this.contactPhone,
  });

  final String address;
  final double latitude;
  final double longitude;
  final String? contactName;
  final String? contactPhone;

  Map<String, dynamic> toJson() => {
    'address': address,
    'latitude': latitude.toString(),
    'longitude': longitude.toString(),
    if (contactName != null && contactName!.isNotEmpty)
      'contact_name': contactName,
    if (contactPhone != null && contactPhone!.isNotEmpty)
      'contact_phone': contactPhone,
  };
}
