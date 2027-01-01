import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/views/services/service_slots_mixin.dart';

void main() {
  // At 12:25 in Mauritania a phone in India (17:55) showed today's 2-4 PM and
  // 4-6 PM laundry slots as closed. Slots come as plain Mauritania times.
  DateTime slotIn(Duration offset) {
    final utc = DateTime.now().toUtc().add(offset);
    return DateTime.parse(
      utc.toIso8601String().replaceFirst('Z', '').split('.').first,
    );
  }

  test('a slot later today in Mauritania stays open in any time zone', () {
    expect(serviceSlotStillAhead(slotIn(const Duration(hours: 2))), isTrue);
  });

  test('a slot that has begun in Mauritania is closed', () {
    expect(serviceSlotStillAhead(slotIn(const Duration(hours: -2))), isFalse);
  });
}
