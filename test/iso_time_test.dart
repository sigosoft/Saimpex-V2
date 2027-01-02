import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/utils/store_labels.dart';

/// Server times are shown in Mauritania time (UTC), not the phone's zone. No
/// translations are loaded here, so the month shows as its key.
// No locale set: the app default is Arabic, dates are right to left.
final _rli = String.fromCharCode(0x2067);
final _pdi = String.fromCharCode(0x2069);

void main() {
  String local(String iso) {
    final t = DateTime.parse(iso).toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${two(t.day)} svc_month_${t.month} ${t.year}, '
        '${two(hour)}:${two(t.minute)} ${t.hour < 12 ? 'pw_am' : 'pw_pm'}';
  }

  test('ISO step times are shown in Mauritania time', () {
    expect(
      readableIsoTime('2026-11-03T10:00:00+05:30'),
      '$_rli${local('2026-11-03T10:00:00+05:30')}$_pdi',
    );
    expect(readableIsoTime(null), '');
    expect(readableIsoTime('03 Nov 2026 10:00 AM'), '');
  });

  test('laundry windows show start – end, end date only when it differs', () {
    const start = '2026-11-12T08:00:00+00:00';
    const end = '2026-11-12T10:00:00+00:00';
    final from = local(start);
    final to = local(end);
    final sameDay =
        DateTime.parse(start).toUtc().day == DateTime.parse(end).toUtc().day;
    expect(
      readableWindow({'start_iso': start, 'end_iso': end}),
      '$_rli$from – ${sameDay ? to.split(', ').last : to}$_pdi',
    );
    expect(
      readableWindow({'start_iso': start, 'end_iso': null}),
      '$_rli$from$_pdi',
    );
    expect(readableWindow(null), '');
    expect(readableWindow({'start_iso': null}), '');
  });
}
