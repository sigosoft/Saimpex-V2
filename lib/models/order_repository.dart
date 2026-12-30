import 'package:dio/dio.dart';
import 'package:get/get.dart' show Trans;

import '../core/network/api_constants.dart';
import '../core/network/api_exception.dart';
import '../core/network/api_message.dart';
import '../core/network/dio_client.dart';
import 'package:saimpex_v2/utils/mauritania_time.dart';

class OrderRepository {
  OrderRepository(this._client);

  final DioClient _client;

  Future<Map<String, dynamic>> checkoutSummary({
    required bool selfPickup,
    required double latitude,
    required double longitude,
    required String location,
    required bool usePoints,
    required String language,
    String couponCode = '',
    bool version2 = false,
    // The cart the screen shows: checkout must price that one (R2-BUG-001).
    int? cartId,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        version2
            ? ApiConstants.checkoutSummaryV2
            : ApiConstants.checkoutSummary,
        data: {
          'is_self_pickup': selfPickup ? '1' : '0',
          'lat': latitude.toString(),
          'long': longitude.toString(),
          'location': location,
          'coupon_code': couponCode.trim(),
          'use_points': usePoints ? '1' : '0',
          if (cartId != null) 'cart_id': '$cartId',
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  Future<Map<String, dynamic>> checkout({
    required bool selfPickup,
    required double latitude,
    required double longitude,
    required String location,
    required String paymentType,
    required String language,
    int? cartId,
    String couponCode = '',
    String redeemAmount = '0',
    String note = '',
    bool version2 = true,
    bool useWallet = false,
    DateTime? scheduledFor,
  }) async {
    final fields = <String, dynamic>{
      'is_self_pickup': selfPickup ? '1' : '0',
      'lat': latitude.toString(),
      'long': longitude.toString(),
      'location': location,
      'coupon_code': couponCode.trim(),
      'payment_type': paymentType,
      'redeem_amount': redeemAmount,
      'notes': note,
      'order_note': note,
      // Split payment: with payment_type 2 the wallet pays what it can and
      // Masrvi charges the rest (online_amount).
      if (useWallet) 'use_wallet': '1',
      // Pre-order: delivered at this time instead of now.
      if (scheduledFor != null)
        'scheduled_for': scheduledForValue(scheduledFor),
    };
    // Both checkouts take the cart the customer saw; without it the server
    // picks the newest cart, which can be another store's (R2-BUG-001).
    if (cartId != null) fields['cart_id'] = '$cartId';
    final envelope = await _send(
      () => _client.dio.post(
        version2 ? ApiConstants.checkoutV2 : ApiConstants.checkout,
        data: FormData.fromMap(fields),
        options: Options(
          // Placing an order can take longer than 30 s on a slow server; the
          // order may still be placed when the app gives up waiting.
          sendTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 90),
        ),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// Restaurant (catalog) cart totals (catalog/checkoutSummary): `sub_total`,
  /// `delivery_charge`, `tax`, `coupon_code`, `coupon_discount` and
  /// `grand_total` (after the coupon and points), and the store points this
  /// cart can take (`redeem_points_usable`, `redeem_points_amount`), taken off
  /// when [usePoints] (`points_discount`). An invalid [couponCode] is a 422 with
  /// the reason.
  Future<Map<String, dynamic>> catalogCheckoutSummary({
    required bool selfPickup,
    required double latitude,
    required double longitude,
    required String location,
    required String language,
    String couponCode = '',
    bool usePoints = false,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.catalogCheckoutSummary,
        data: FormData.fromMap({
          'is_self_pickup': selfPickup ? '1' : '0',
          'lat': latitude.toString(),
          'long': longitude.toString(),
          'location': location,
          if (couponCode.trim().isNotEmpty) 'coupon_code': couponCode.trim(),
          if (usePoints) 'use_points': '1',
        }),
      ),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// Restaurant (catalog) checkout; the cart is the server-side catalog cart.
  Future<Map<String, dynamic>> catalogCheckout({
    required bool selfPickup,
    required double latitude,
    required double longitude,
    required String location,
    required String paymentType,
    required String language,
    String note = '',
    bool useWallet = false,
    DateTime? scheduledFor,
    String couponCode = '',
    bool usePoints = false,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.catalogCheckout,
        data: FormData.fromMap({
          if (couponCode.trim().isNotEmpty) 'coupon_code': couponCode.trim(),
          if (usePoints) 'use_points': '1',
          'is_self_pickup': selfPickup ? '1' : '0',
          'lat': latitude.toString(),
          'long': longitude.toString(),
          'location': location,
          'payment_type': paymentType,
          'notes': note,
          'order_note': note,
          if (useWallet) 'use_wallet': '1',
          if (scheduledFor != null)
            'scheduled_for': scheduledForValue(scheduledFor),
        }),
        options: Options(
          // Placing an order can take longer than 30 s on a slow server; the
          // order may still be placed when the app gives up waiting.
          sendTimeout: const Duration(seconds: 90),
          receiveTimeout: const Duration(seconds: 90),
        ),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// Restaurant (catalog) order detail, looked up by order_id.
  Future<Map<String, dynamic>> catalogOrderDetail({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.catalogOrderDetail,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  Future<Map<String, dynamic>> masrviSession(String language) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.masrviSession),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// Pays a pending online order by `wallet` or switches it to `cash`
  /// (API §6.59). Throws [ApiException] with the server's message on 422.
  Future<String> switchPayment({
    required int orderId,
    required String method,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.switchPayment(orderId),
        data: {'method': method},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return envelope.message;
  }

  Future<Map<String, dynamic>> masrviInit({
    required int orderId,
    required String amount,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.masrviInit,
        data: {'order_id': '$orderId', 'test_amount': amount},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  Future<String> checkDelivery({
    required double latitude,
    required double longitude,
    required int vendorId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.checkDeliveryAvailability,
        data: {
          'latitude': latitude.toString(),
          'longitude': longitude.toString(),
          'vendor_id': '$vendorId',
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return envelope.message;
  }

  Future<Map<String, dynamic>> orderDetails({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.orderDetails,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// The signed link to the printable invoice of a delivered order
  /// (GET orderInvoice), the same page the WhatsApp invoice opens.
  Future<String> invoiceUrl({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.orderInvoice,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    final url = '${asJsonMap(envelope.data)?['invoice_url'] ?? ''}'.trim();
    if (url.isEmpty || url == 'null') {
      throw ApiException('orders_invoice_unavailable'.tr);
    }
    return url;
  }

  Future<String> cancelOrder({
    required int orderId,
    required String language,
    // The reason the customer picked (max 255), kept in the timeline (#177).
    String? reason,
  }) async {
    final trimmed = reason?.trim() ?? '';
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.cancelOrder,
        data: {
          'order_id': '$orderId',
          if (trimmed.isNotEmpty)
            'reason': trimmed.length > 255
                ? trimmed.substring(0, 255)
                : trimmed,
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return envelope.message;
  }

  /// What the store proposed for a grocery order (orders/{id}/substitutions):
  /// `order_total`, `amount_due`, `timeout_minutes` and `substitutions[]`.
  Future<Map<String, dynamic>> substitutions({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.orderSubstitutions(orderId)),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// Accepts or rejects one proposal. Returns the updated substitution with
  /// `order_total` and `amount_due`. 409 when it was already decided.
  Future<Map<String, dynamic>> respondSubstitution({
    required int substitutionId,
    required bool accept,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.substitutionRespond(substitutionId),
        data: {'accept': accept ? 1 : 0},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// Pays an order's `amount_due` online instead of cash at the door
  /// (orders/{id}/payDue). Returns the Masrvi `payment_url`.
  Future<String?> payDue({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.orderPayDue(orderId),
        data: <String, dynamic>{},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final url = '${asJsonMap(envelope.data)?['payment_url'] ?? ''}'.trim();
    return url.isEmpty || url == 'null' ? null : url;
  }

  /// The times a pre-order can be scheduled for (GET preorder/window):
  /// `earliest` and `latest`, in Mauritania time.
  Future<({DateTime earliest, DateTime latest})> preorderWindow(
    String language,
  ) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.preorderWindow),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    final earliest = DateTime.tryParse('${data['earliest'] ?? ''}');
    final latest = DateTime.tryParse('${data['latest'] ?? ''}');
    if (earliest == null || latest == null) {
      throw ApiException('core_delivery_times_failed'.tr);
    }
    return (
      earliest: toMauritaniaTime(earliest),
      latest: toMauritaniaTime(latest),
    );
  }

  /// The customer's open pre-orders of every type, soonest first
  /// (GET preorders): `order_id`, `order_code`, `order_type`, `status`,
  /// `total`, `scheduled_for`, `is_self_pickup`, `vendor`.
  Future<List<Map<String, dynamic>>> preorders(String language) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.preorders),
      language,
    );
    final rows = asJsonMap(envelope.data)?['orders'];
    if (rows is! List) return const [];
    return [
      for (final row in rows)
        if (row is Map) Map<String, dynamic>.from(row),
    ];
  }

  /// [time] as ISO 8601 in Mauritania time, as checkout's `scheduled_for`
  /// requires (e.g. 2026-11-02T13:30:00+00:00). It used to send the phone's
  /// offset, so "8-10 AM" from a phone set to India became 02:30 GMT.
  static String scheduledForValue(DateTime time) {
    final stamp =
        toMauritaniaTime(time).toIso8601String().split('.').first.replaceAll('Z', '');
    return '$stamp+00:00';
  }

  /// Whether the customer may use Pay After Delivery (`can_use`), why not
  /// (`blocked_reason`), and their unpaid PAD orders (customer/payAfterDelivery).
  Future<Map<String, dynamic>> payAfterDeliveryStatus(String language) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.payAfterDelivery),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// Payment types Admin has switched on (customer/paymentMethods), e.g.
  /// {'1', '2', '3'}. Throws when the server doesn't send the list.
  Future<Set<String>> enabledPaymentTypes(String language) async {
    final envelope = await _send(
      () => _client.dio.get(ApiConstants.paymentMethods),
      language,
    );
    final methods = (asJsonMap(envelope.data) ?? {})['payment_methods'];
    if (methods is! List) {
      throw ApiException('core_payment_methods_missing'.tr);
    }
    final enabled = <String>{};
    for (final method in methods) {
      final map = asJsonMap(method);
      if (map == null) continue;
      if (map['enabled'] == true || map['enabled'] == 1) {
        enabled.add('${map['payment_type']}');
      }
    }
    return enabled;
  }

  /// Pays a delivered Pay After Delivery order. [method] is `online` (returns
  /// `payment_url`) or `wallet` (paid now; returns the new `balance`).
  Future<Map<String, dynamic>> payAfterDeliveryPay({
    required int orderId,
    required String method,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.payAfterDeliveryPay(orderId),
        data: {'method': method},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// A new Masrvi `payment_url` for an unpaid online courier order or service
  /// booking (orders/{id}/payOnline). 404 when nothing is due.
  Future<String?> payOnline({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.orderPayOnline(orderId),
        data: <String, dynamic>{},
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    final url = '${asJsonMap(envelope.data)?['payment_url'] ?? ''}'.trim();
    return url.isEmpty || url == 'null' ? null : url;
  }

  Future<Map<String, dynamic>> trackOrder({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.trackOrder,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  /// Road path for the tracking map: `{order_id, route}`, where `route` is
  /// `{encoded_polyline, distance_meters, duration_seconds}` or null.
  Future<Map<String, dynamic>> orderRoute({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.orderRoute,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    return asJsonMap(envelope.data) ?? <String, dynamic>{};
  }

  /// Coupons the customer can use now at [vendorId]. Without it the server
  /// uses the store of the current cart.
  Future<List<Map<String, dynamic>>> coupons(
    String language, {
    int? vendorId,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.coupons,
        queryParameters: {
          if (vendorId != null && vendorId > 0) 'vendor_id': vendorId,
        },
      ),
      language,
    );
    final data = envelope.data;
    final raw = data is List
        ? data
        : (asJsonMap(data)?['coupons'] ?? asJsonMap(data)?['data']);
    if (raw is! List) return const [];
    final coupons = <Map<String, dynamic>>[];
    for (final entry in raw) {
      final coupon = asJsonMap(entry);
      if (coupon == null) continue;
      final code = '${coupon['code'] ?? coupon['coupon_code'] ?? ''}'.trim();
      if (code.isEmpty) continue;
      final name = '${coupon['name_$language'] ?? coupon['name_en'] ?? ''}'
          .trim();
      // type 1 is a flat amount off, type 2 a percentage of the order.
      final value = num.tryParse('${coupon['discount_value'] ?? ''}') ?? 0;
      final shown = value == value.roundToDouble()
          ? '${value.toInt()}'
          : '$value';
      final isPercent = '${coupon['type']}' == '2';
      final discount = isPercent
          ? 'core_percent_off'.trParams({'value': shown})
          : 'core_coupon_mru_off'.trParams({'amount': shown});
      final validUpto = '${coupon['valid_upto'] ?? ''}'.split(' ').first;
      coupons.add({
        'code': code,
        'title': name.isEmpty ? code : name,
        'subtitle': validUpto.isEmpty
            ? ''
            : 'core_valid_until'.trParams({'date': validUpto}),
        'discount': value > 0 ? discount : '',
        'discountValue': value > 0 ? shown : '',
        'isPercent': isPercent,
      });
    }
    return coupons;
  }

  Future<String> applyCoupon({
    required String couponCode,
    required num orderAmount,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.applyCoupon,
        data: {
          'coupon_code': couponCode.trim(),
          'order_amount': orderAmount.toString(),
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return envelope.message;
  }

  Future<Map<String, dynamic>> rating({
    required int orderId,
    required String language,
  }) async {
    final envelope = await _send(
      () => _client.dio.get(
        ApiConstants.rating,
        queryParameters: {'order_id': orderId},
      ),
      language,
    );
    final data = asJsonMap(envelope.data) ?? <String, dynamic>{};
    data['message'] = envelope.message;
    return data;
  }

  Future<String> submitRating({
    required int orderId,
    required int vendorRating,
    required int driverRating,
    required String language,
    String vendorComment = '',
    String driverComment = '',
    List<String> vendorTags = const [],
    List<String> driverTags = const [],
    // Home cleaning with an assigned cleaner: rated apart from the business.
    int cleanerRating = 0,
    String cleanerComment = '',
    // Per-item ratings: {product_id, product_type (1 food, 2 grocery),
    // rating}; only rated items.
    List<Map<String, dynamic>> products = const [],
  }) async {
    final envelope = await _send(
      () => _client.dio.post(
        ApiConstants.submitRating,
        data: {
          'order_id': '$orderId',
          'vendor_rating': '$vendorRating',
          'vendor_comment': vendorComment,
          if (vendorTags.isNotEmpty) 'vendor_tags': vendorTags,
          // The API accepts 1-5 only, so an unrated driver is left out.
          if (driverRating > 0) 'driver_rating': '$driverRating',
          if (driverRating > 0) 'driver_comment': driverComment,
          if (driverRating > 0 && driverTags.isNotEmpty)
            'driver_tags': driverTags,
          if (cleanerRating > 0) 'cleaner_rating': '$cleanerRating',
          if (cleanerRating > 0) 'cleaner_comment': cleanerComment,
          'products': products.isEmpty ? '' : products,
        },
        options: Options(contentType: Headers.jsonContentType),
      ),
      language,
    );
    return envelope.message;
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
