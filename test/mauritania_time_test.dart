import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/models/order_repository.dart';
import 'package:saimpex_v2/utils/mauritania_time.dart';

// HS-04: times are Mauritania time (GMT) whatever zone the phone is in.
void main() {
  test('a server time with an offset keeps its GMT clock', () {
    final t = parseMauritaniaTime('2026-12-01T18:03:00+00:00')!;
    expect([t.hour, t.minute], [18, 3]);
  });

  test('a server time without an offset keeps its fields', () {
    final t = parseMauritaniaTime('2026-12-01 18:03:00')!;
    expect(t.isUtc, isTrue);
    expect([t.day, t.hour, t.minute], [1, 18, 3]);
  });

  test('a pre-order slot is sent as Nouakchott time', () {
    final slot = DateTime.utc(2026, 12, 4, 8);
    expect(
      OrderRepository.scheduledForValue(slot),
      '2026-12-04T08:00:00+00:00',
    );
  });
}
