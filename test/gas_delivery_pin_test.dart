// The customer needs the delivery PIN at the door: the gas booking page shows
// it while a driver is on the order.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:saimpex_v2/core/network/api_exception.dart';
import 'package:saimpex_v2/models/service_repository.dart';
import 'package:saimpex_v2/views/services/gas_booking_detail_screen.dart';

class _FakeServices extends Fake implements ServiceRepository {
  _FakeServices(this.booking, {this.pin = '0421', this.pinFails = false});

  final Map<String, dynamic> booking;
  final String pin;
  final bool pinFails;
  int pinCalls = 0;

  @override
  Future<Map<String, dynamic>> fetchBooking({
    required int orderId,
    required String language,
  }) async => {
    'booking': {
      'id': orderId,
      'order_code': 'GS1',
      'vertical': 'gas',
      'total': 200,
      ...booking,
    },
  };

  @override
  Future<String> fetchDeliveryPin({
    required int orderId,
    required String language,
  }) async {
    pinCalls++;
    if (pinFails) throw const ApiException('offline');
    return pin;
  }
}

void main() {
  tearDown(Get.reset);

  Future<_FakeServices> open(WidgetTester tester, _FakeServices fake) async {
    Get.put<ServiceRepository>(fake);
    await tester.pumpWidget(
      const GetMaterialApp(
        home: GasBookingDetailScreen(booking: {'apiOrderId': 7}),
      ),
    );
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('shows the PIN while the driver is on the way', (tester) async {
    await open(tester, _FakeServices({'status': 8}));
    expect(find.text('0421'), findsOneWidget);
  });

  testWidgets('shows the PIN once a driver is assigned', (tester) async {
    await open(tester, _FakeServices({'status': 4, 'delivery_boy_id': 9}));
    expect(find.text('0421'), findsOneWidget);
  });

  testWidgets('no PIN before a driver, after delivery or when cancelled', (
    tester,
  ) async {
    for (final status in [1, 2, 9, 10]) {
      final fake = await open(
        tester,
        _FakeServices({
          'status': status,
          'delivery_boy_id': status > 8 ? 9 : null,
        }),
      );
      expect(fake.pinCalls, 0, reason: 'status $status');
      expect(find.text('0421'), findsNothing, reason: 'status $status');
      await tester.pumpWidget(const SizedBox());
      Get.reset();
    }
  });

  testWidgets('no card when the order needs no PIN', (tester) async {
    await open(tester, _FakeServices({'status': 8}, pin: ''));
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
  });

  testWidgets('the booking still opens when the PIN fails', (tester) async {
    await open(tester, _FakeServices({'status': 8}, pinFails: true));
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    expect(find.byType(GasBookingDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
