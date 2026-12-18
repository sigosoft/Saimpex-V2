// The tracking PIN card follows the server's per-order flag
// (`delivery_pin_required`), never the admin setting.

import 'package:flutter_test/flutter_test.dart';

import 'package:saimpex_v2/models/order_tracking.dart';

OrderTracking _track(Map<String, dynamic> data) => OrderTracking.fromJson(data);

void main() {
  test('PIN required and present: card shows', () {
    final t = _track({'delivery_pin_required': true, 'delivery_pin': '4821'});
    expect(t.deliveryPinRequired, isTrue);
    expect(t.showsDeliveryPin, isTrue);
  });

  test('PIN not required: no card, even if a PIN came', () {
    final t = _track({'delivery_pin_required': false, 'delivery_pin': '4821'});
    expect(t.showsDeliveryPin, isFalse);
  });

  test('PIN not required and null: no card, no crash', () {
    final t = _track({'delivery_pin_required': false, 'delivery_pin': null});
    expect(t.deliveryPin, isEmpty);
    expect(t.showsDeliveryPin, isFalse);
  });

  test('required but no PIN yet: no empty card', () {
    final t = _track({'delivery_pin_required': true, 'delivery_pin': null});
    expect(t.showsDeliveryPin, isFalse);
  });

  test('flag as 1 / "0" strings', () {
    expect(
      _track({'delivery_pin_required': 1, 'delivery_pin': '1111'})
          .showsDeliveryPin,
      isTrue,
    );
    expect(
      _track({'delivery_pin_required': '0', 'delivery_pin': '1111'})
          .showsDeliveryPin,
      isFalse,
    );
  });

  test('older server without the flag: follows the PIN', () {
    expect(_track({'delivery_pin': '1111'}).showsDeliveryPin, isTrue);
    expect(_track({'delivery_pin': null}).showsDeliveryPin, isFalse);
  });
}
