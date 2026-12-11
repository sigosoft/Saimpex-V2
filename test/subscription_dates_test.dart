import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/utils/store_labels.dart';

void main() {
  // No translations are loaded here, so keys show as themselves.
  test('subscription dates: today, tomorrow, else the day', () {
    final now = DateTime(2026, 12, 10, 15, 30);
    expect(readableDay('2026-12-10 08:00:00', now: now), 'svc_today');
    expect(readableDay('2026-12-11', now: now), 'svc_tomorrow');
    expect(readableDay('11-Dec-2026', now: now), 'svc_tomorrow');
    expect(
      readableDay('2026-11-06 08:00:00', now: now),
      '06 svc_month_11 \u200E2026',
    );
    expect(readableDay('06-Nov-2026', now: now), '06 svc_month_11 \u200E2026');
    expect(readableDay('', now: now), '');
    expect(readableDay(null, now: now), '');
    expect(readableDay('soon', now: now), 'soon');
  });
}
