import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/models/order_tracking.dart';
import 'package:saimpex_v2/utils/order_status_label.dart';

void main() {
  // No translations are loaded here, so .tr returns the key.
  test('C-B26: a finished self-pickup order says picked up', () {
    expect(orderStatusLabel(9, 'Delivered'), 'core_status_9');
    expect(
      orderStatusLabel(9, 'Delivered', selfPickup: true),
      'core_status_9_pickup',
    );
    expect(orderStatusLabel(4, 'Ready', selfPickup: true), 'core_status_4');
    expect(
      OrderTracking.fromJson(const {
        'status': 9,
        'is_self_pickup': 1,
      }).statusText,
      'core_status_9_pickup',
    );
  });
}
