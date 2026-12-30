// LOY-01: store points on a restaurant (catalog) cart.

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:saimpex_v2/core/network/dio_client.dart';
import 'package:saimpex_v2/core/storage/session_store.dart';
import 'package:saimpex_v2/models/order_repository.dart';

Future<(OrderRepository, List<RequestOptions>)> _orders() async {
  SharedPreferences.setMockInitialValues({});
  final session = SessionStore();
  await session.init();
  final client = DioClient(session);
  final sent = <RequestOptions>[];
  client.dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        sent.add(options);
        handler.resolve(
          Response(
            requestOptions: options,
            statusCode: 200,
            data: {
              'status': true,
              'data': <String, dynamic>{
                'grand_total': 198,
                'points_discount': 80,
              },
              'message': {
                'message_en': ['Done'],
              },
            },
          ),
        );
      },
    ),
  );
  return (OrderRepository(client), sent);
}

Map<String, String> _fields(RequestOptions request) =>
    Map.fromEntries((request.data as FormData).fields);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('summary and checkout ask for the points only when chosen', () async {
    final (orders, sent) = await _orders();
    for (final use in [true, false]) {
      final summary = await orders.catalogCheckoutSummary(
        selfPickup: false,
        latitude: 18.1,
        longitude: -15.9,
        location: 'Ksar',
        language: 'en',
        usePoints: use,
      );
      expect(summary['points_discount'], 80);
      await orders.catalogCheckout(
        selfPickup: false,
        latitude: 18.1,
        longitude: -15.9,
        location: 'Ksar',
        paymentType: '1',
        language: 'en',
        usePoints: use,
      );
    }
    expect(sent.map((r) => _fields(r)['use_points']), ['1', '1', null, null]);
  });
}
