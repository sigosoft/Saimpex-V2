import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/models/service_booking_detail.dart';

void main() {
  ServiceBookingDetail booking(Map<String, dynamic> price) =>
      ServiceBookingDetail.fromJson({
        'booking': {'id': 1, 'vertical': 'gas', 'status': 1, ...price},
      });

  test('a gas booking has the delivery fee the customer pays', () {
    expect(booking({'delivery_fee': 22.2}).deliveryFee, 22.2);
    expect(booking({'delivery_fee': '22.20'}).deliveryFee, 22.2);
  });

  test('no fee from an older server: nothing to show', () {
    expect(booking({}).deliveryFee, 0);
  });
}
