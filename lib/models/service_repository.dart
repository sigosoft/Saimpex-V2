import 'package:dio/dio.dart';
import '../utils/store_labels.dart';
import 'package:get/get.dart' show Trans;

import '../core/network/api_constants.dart';
import '../core/network/api_exception.dart';
import '../core/network/api_message.dart';
import '../core/network/dio_client.dart';
import '../utils/currency.dart';

/// Service verticals (car wash, home cleaning, laundry): providers,
/// slots, quotes and bookings.
class ServiceRepository {
  ServiceRepository(this._client);

  final DioClient _client;

  static const carWash = 'car_wash';
  static const homeCleaning = 'home_cleaning';
  static const laundry = 'laundry';
  static const gas = 'gas';

  final Map<String, Future<ServiceHome>> _homeCache = {};

  /// A service vertical's home data (`POST customer/serviceHome`): Admin's
  /// banner images for it (Sliders → Laundry / Car wash / Home cleaning) and
  /// the active service types with their names in [language]. Loaded once
  /// per vertical and language; a failed load is retried next time.
  Future<ServiceHome> fetchServiceHome({
    required String vertical,
    required String language,
  }) {
    final key = '$vertical/$language';
    return _homeCache[key] ??= () async {
      try {
        final envelope = await _send(
          () => _client.dio.post(
            ApiConstants.serviceHome,
            data: {'vertical': vertical},
          ),
          language,
        );
        final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
        String text(dynamic value) => '${value ?? ''}'.trim();
        return ServiceHome(
          sliderImages: [
            for (final row in _maps(data['sliders']))
              if (ApiConstants.mediaUrl(text(row['image'])) case final url?)
                if (url.isNotEmpty) url,
          ],
          types: [
            for (final row in _maps(data['service_types']))
              if (text(row['name_en']).isNotEmpty)
                (
                  id: int.tryParse(text(row['id'])) ?? 0,
                  nameEn: text(row['name_en']),
                  name: text(row['name_$language']).isNotEmpty
                      ? text(row['name_$language'])
                      : text(row['name_en']),
                ),
          ],
        );
      } catch (_) {
        _homeCache.remove(key);
        rethrow;
      }
    }();
  }

  /// Providers near the given point, shaped for the provider cards.
  Future<List<Map<String, String>>> fetchProviders({
    required String vertical,
    required double latitude,
    required double longitude,
    required String language,
    int limit = 20,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.serviceProviders,
        queryParameters: {
          'vertical': vertical,
          'latitude': latitude,
          'longitude': longitude,
          'limit': limit,
        },
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final page = asJsonMap(data['providers']) ?? <String, dynamic>{};
    return _maps(page['data']).map(_providerCard).toList();
  }

  /// One provider with its active services and the next available slots.
  Future<Map<String, dynamic>> fetchProvider({
    required int vendorId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.serviceProvider,
        queryParameters: {'vendor_id': vendorId},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    return {
      'provider': asJsonMap(data['provider']) ?? <String, dynamic>{},
      'services': _maps(data['services']),
      'slots': data['slots'],
    };
  }

  /// Bookable slots for a provider, optionally for one date (yyyy-MM-dd).
  Future<dynamic> fetchSlots({
    required int vendorId,
    required String language,
    String? date,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.serviceSlots,
        queryParameters: {'vendor_id': vendorId, 'date': ?date},
      ),
      language,
    );
    return envelope.data;
  }

  /// Price breakdown for a booking request without placing it.
  Future<Map<String, dynamic>> quote({
    required Map<String, dynamic> request,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.serviceQuote,
        data: request,
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// Places a booking. Needs a session. Returns the created booking.
  Future<({String message, Map<String, dynamic> booking})> book({
    required Map<String, dynamic> request,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.serviceBook,
        data: request,
        // Creating the booking and its payment link can take a while on dev
        // (about 25 s seen): a timeout here would hide a booking that exists.
        options: Options(
          contentType: Headers.jsonContentType,
          receiveTimeout: const Duration(seconds: 90),
        ),
      ),
      language,
    );
    return (
      message: envelope.message,
      booking: asJsonMap(envelope.data) ?? <String, dynamic>{},
    );
  }

  /// The customer's service bookings, newest first. All verticals unless
  /// [vertical] is given.
  Future<({List<Map<String, dynamic>> bookings, int currentPage, int lastPage})>
  fetchBookings({
    required String language,
    String? vertical,
    int page = 1,
    int limit = 20,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.serviceBookings,
        queryParameters: {'vertical': ?vertical, 'page': page, 'limit': limit},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final pageData = asJsonMap(data['bookings']) ?? <String, dynamic>{};
    return (
      bookings: _maps(pageData['data']),
      currentPage: _asInt(pageData['current_page']) ?? page,
      lastPage: _asInt(pageData['last_page']) ?? page,
    );
  }

  /// One booking with its status timeline.
  Future<Map<String, dynamic>> fetchBooking({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.serviceBooking,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// The PIN the customer gives the driver at the door, '' when the order
  /// needs none (or is finished).
  Future<String> fetchDeliveryPin({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.orderDeliveryPin(orderId)),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    return data['required'] == true
        ? '${data['delivery_pin'] ?? ''}'.trim()
        : '';
  }

  /// Moves a pending booking to another slot (R2-BUG-014). [start] and [end]
  /// are "yyyy-MM-dd HH:mm:ss"; the server re-checks the slot.
  Future<String> rescheduleBooking({
    required int orderId,
    required String start,
    String? end,
    required String slotLabel,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.serviceReschedule,
        data: {
          'order_id': orderId,
          'scheduled_for': start,
          'slot_end': ?end,
          'slot_label': slotLabel,
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return envelope.message;
  }

  /// Cancels a booking. `refunded` is what went back to the wallet: 0 for a
  /// cash booking, null when the server does not say.
  Future<({String message, num? refunded})> cancelBooking({
    required int orderId,
    required String reason,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.serviceCancel,
        data: {'order_id': orderId, 'reason': reason},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data);
    return (
      message: envelope.message,
      refunded: num.tryParse('${data?['refunded_amount'] ?? ''}'),
    );
  }

  /// Provider row shaped like the existing provider cards. Laundry cards also
  /// read ready/tag/price keys.
  Map<String, String> _providerCard(Map<String, dynamic> row) {
    String text(dynamic value) => '${value ?? ''}'.trim();
    final rating = double.tryParse(text(row['rating'])) ?? 0;
    final rate = text(row['starting_rate']);
    // rate_unit is English ("item", "piece", "kg").
    final unit = switch (text(row['rate_unit']).toLowerCase()) {
      'item' => 'svc_unit_item'.tr,
      'piece' => 'svc_unit_piece'.tr,
      'kg' => 'svc_unit_kg'.tr,
      final other => other,
    };
    // The server sends these two in English only ("Open", "1.4 km away"):
    // rebuilt from the app's own texts so they follow the app language.
    final availability = switch (text(row['availability'])) {
      'Open' || '' => 'core_open'.tr,
      'Currently closed' => 'core_home_closed'.tr,
      'Temporarily not accepting orders' =>
        '${'core_home_temp_closed_line1'.tr} ${'core_home_temp_closed_line2'.tr}',
      final other => other,
    };
    final km = double.tryParse(text(row['distance_km']));
    final distance = km == null
        ? text(row['distance_label'])
        : 'svc_km_away'.trParams({
            'km': km == km.roundToDouble()
                ? km.toInt().toString()
                : km.toStringAsFixed(1),
          });
    return {
      'id': text(row['id']),
      // For "Get Directions" (the provider list sends them).
      'latitude': text(row['latitude']),
      'longitude': text(row['longitude']),
      'address': text(row['address']),
      'name': text(row['name']).isEmpty ? 'Provider' : text(row['name']),
      'rating': rating > 0 ? rating.toStringAsFixed(1) : 'core_new'.tr,
      'distance': distance,
      'price': rate.replaceAll(' MRU', ''),
      'points': availability,
      'image': ApiConstants.mediaUrl(text(row['image'])) ?? '',
      'isOpen': row['is_open'] == true ? '1' : '0',
      // hours_label is English ("Open until 11:59 PM"); open_until gives
      // the time to put in the app's own text.
      'ready': text(row['open_until']).isNotEmpty
          ? 'svc_open_until'.trParams({
              'time': clockLabel(text(row['open_until'])),
            })
          : text(row['hours_label']).isEmpty
          ? availability
          : text(row['hours_label']),
      'tag1': 'svc_starting_from'.tr,
      'price1': rate.isEmpty ? '—' : startingRateLabel(rate, unit),
      'tag2': 'core_rating'.tr,
      'price2': rating > 0 ? '${rating.toStringAsFixed(1)} ★' : 'core_new'.tr,
    };
  }

  List<Map<String, dynamic>> _maps(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((entry) => asJsonMap(entry))
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  int? _asInt(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('${value ?? ''}');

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
        // A refusal sent with status false (HS-18): show the server's reason
        // through the screens' ApiException handling instead of escaping it.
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

/// A provider's starting rate in the app language. The server sends English
/// text ("40 MRU", "40 MRU/kg") plus a unit ("item", "kg", "metre"), which
/// showed as "40 MRU/item" in Arabic.
String startingRateLabel(String rate, String unit) {
  final amount = RegExp(r'\d+(?:[.,]\d+)?').firstMatch(rate)?.group(0);
  if (amount == null) return localizeMru(rate);
  final slash = rate.indexOf('/');
  final u =
      (unit.isNotEmpty
              ? unit
              : slash >= 0
              ? rate.substring(slash + 1)
              : '')
          .trim()
          .toLowerCase();
  return switch (u) {
    '' => mruAmount(amount),
    'item' || 'piece' => 'svc_price_per_item'.trParams({'amount': amount}),
    'kg' => 'svc_price_per_kg'.trParams({'amount': amount}),
    'm' || 'metre' || 'meter' => 'svc_price_per_m'.trParams({'amount': amount}),
    _ => '${mruAmount(amount)}/$u',
  };
}

/// What `customer/serviceHome` gives a service vertical's home screen.
class ServiceHome {
  const ServiceHome({required this.sliderImages, required this.types});

  /// Full image URLs of Admin's active sliders for the vertical.
  final List<String> sliderImages;

  /// Active service types; [name] is in the requested language.
  final List<({int id, String nameEn, String name})> types;
}
