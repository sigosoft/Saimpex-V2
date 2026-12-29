import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/models/service_booking_detail.dart';

ServiceBookingDetail _detail(
  int status, {
  String? place = 'home',
  String vertical = 'car_wash',
  List<int> log = const [],
}) => ServiceBookingDetail.fromJson({
  'booking': {'id': 1, 'vertical': vertical, 'status': status, 'place': place},
  'timeline': [
    for (final s in log) {'status': s, 'created_at': '2026-12-30 10:00:00'},
  ],
});

void main() {
  test('only a car wash away from the station is a visit', () {
    for (final place in ['home', 'workplace', 'other']) {
      expect(_detail(2, place: place).isCarWashVisit, isTrue);
    }
    expect(_detail(2, place: 'station').isCarWashVisit, isFalse);
    expect(_detail(2, place: null).isCarWashVisit, isFalse);
    expect(_detail(2, vertical: 'laundry').isCarWashVisit, isFalse);
  });

  test('steps fill in order: on the way, arrived, washing', () {
    List<bool> steps(ServiceBookingDetail d) => [
      for (final s in [1, 8, 6, 3]) d.visitStepDone(s),
    ];
    expect(steps(_detail(8, log: [2, 8])), [true, true, false, false]);
    expect(steps(_detail(6, log: [2, 8, 6])), [true, true, true, false]);
    // The provider went straight to washing.
    expect(steps(_detail(3, log: [2, 3])), [true, true, true, true]);
    expect(steps(_detail(9, log: [2, 3, 9])), [true, true, true, true]);
  });
}
