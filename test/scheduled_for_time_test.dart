import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/views/widgets/scheduled_for_banner.dart';

// ORD-001943: a 2:00 PM slot was shown as 07:30 PM on a phone set to India.
// Without translations loaded, .tr gives the key, so only the clock is checked.
void main() {
  test('a pre-order shows the slot in Mauritania time in any phone zone', () {
    final text = formatScheduledFor('2026-12-28T14:00:00+00:00');
    expect(text, contains('02:00'));
    expect(text, contains('28 '));
  });

  test('the day is the Mauritania day, late in the evening too', () {
    final text = formatScheduledFor('2026-12-28T22:00:00+00:00');
    expect(text, contains('svc_weekday_1'));
    expect(text, contains('28 '));
    expect(text, contains('10:00'));
  });

  test('the same instant sent with another offset shows the same clock', () {
    expect(
      formatScheduledFor('2026-12-28T19:30:00+05:30'),
      formatScheduledFor('2026-12-28T14:00:00+00:00'),
    );
  });

  test('text that is not a time is unchanged', () {
    expect(formatScheduledFor('soon'), 'soon');
  });
}
