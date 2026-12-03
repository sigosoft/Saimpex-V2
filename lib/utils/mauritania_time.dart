/// Every time in the app is shown in Mauritania time (Africa/Nouakchott,
/// UTC+0, no daylight saving), never in the phone's own zone.
///
/// The server stores times in GMT, which is Mauritania time. The app used to
/// convert them to the phone's zone, so a phone set to India showed every
/// order and booking 5h30 later than the vendor app and the admin panel
/// (HS-04, 3 Dec 2026), and a pre-order picked for "8-10 AM" was sent as
/// 08:00+05:30, i.e. 02:30 in Nouakchott. The vendor app does the same
/// (sigosoft/Saimpex_vendor-App#154).
///
/// A Mauritania time is a UTC [DateTime]: its fields are the Nouakchott
/// wall clock, and differences with other instants stay correct.
library;

DateTime toMauritaniaTime(DateTime t) {
  if (t.isUtc) return t;
  // An offset-less server time ("2026-12-01 18:03:00") is parsed as
  // phone-local; its fields are already GMT, so keep them as they are.
  return DateTime.utc(
    t.year,
    t.month,
    t.day,
    t.hour,
    t.minute,
    t.second,
    t.millisecond,
    t.microsecond,
  );
}

/// [raw] parsed as a server time and kept in Mauritania time; null when it
/// isn't a time.
DateTime? parseMauritaniaTime(Object? raw) {
  final time = DateTime.tryParse('${raw ?? ''}'.trim());
  return time == null ? null : toMauritaniaTime(time);
}

/// The current moment as Mauritania wall-clock time. Use it instead of
/// [DateTime.now] for dates and clock times: "Today" labels, date pickers,
/// slot lists. (Pure timers may use the phone clock.)
DateTime mauritaniaNow() => DateTime.now().toUtc();

/// Today's date in Mauritania, at midnight, as a plain date for pickers.
DateTime mauritaniaToday() {
  final now = mauritaniaNow();
  return DateTime(now.year, now.month, now.day);
}
