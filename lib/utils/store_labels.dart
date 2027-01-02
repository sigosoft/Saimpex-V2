import 'currency.dart';
import 'dart:ui' show TextDirection;

import 'package:get/get.dart';

import 'api_language.dart';

final _rtlChar = RegExp(r'[֐-ࣿיִ-﷿ﹰ-﻿]');
final _ltrChar = RegExp(r'[A-Za-z0-9À-ɏ]');

/// The direction of a text from its first strong letter: Arabic → right to
/// left, Latin or a digit → left to right. Used for server texts (addresses)
/// that may be in either script whatever the app language.
TextDirection textDirectionOf(String text) {
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (_rtlChar.hasMatch(char)) return TextDirection.rtl;
    if (_ltrChar.hasMatch(char)) return TextDirection.ltr;
  }
  return TextDirection.ltr;
}

/// Store and product card labels (distance, time, offer, points) in the app's
/// language; the numbers come from the API.
String kmLabel(Object value) => 'core_unit_km'.trParams({'value': '$value'});

String minLabel(Object value) => 'core_unit_min'.trParams({'value': '$value'});

/// "11 h 27 min" (or "11 h" on the hour) in the app's language; the backend
/// writes long delivery times in hours.
String hoursLabel(Object hours, [Object? minutes]) {
  final mins = int.tryParse('${minutes ?? 0}') ?? 0;
  if (mins <= 0) return 'core_unit_hours'.trParams({'hours': '$hours'});
  return 'core_unit_hours_min'.trParams({'hours': '$hours', 'mins': '$mins'});
}

/// An item's own discount (or a coupon): the percentage is exact.
String offLabel(Object value) =>
    'core_percent_off'.trParams({'value': '$value'});

/// A store's offer: the biggest discount among its items, not a discount on
/// everything, so it says "Up to 14% OFF" (BUG-057).
String storeOffLabel(Object value) =>
    'core_store_percent_off'.trParams({'value': '$value'});

String pointsLabel(Object value) =>
    'core_points_available'.trParams({'value': '$value'});

/// A store's minimum order from the API ("150", "150.00", 150) as the amount
/// to show: "150", "99.5"; '' when there is none (missing, 0 or not a number).
String minOrderValue(Object? raw) {
  final n = double.tryParse('${raw ?? ''}'.trim());
  if (n == null || n <= 0) return '';
  return n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);
}

/// "Minimum order: 150 MRU" (currency per app language); '' when none.
String minOrderLabel(Object? raw) {
  final amount = minOrderValue(raw);
  if (amount.isEmpty) return '';
  return 'orders_min_order'.trParams({
    'amount': 'mru'.trParams({'amount': amount}),
  });
}

final _minText = RegExp(
  r'^(\d+(?:\.\d+)?(?:\s*-\s*\d+(?:\.\d+)?)?)\s*min$',
  caseSensitive: false,
);
final _hoursText = RegExp(
  r'^(\d+)\s*h(?:\s+(\d+)\s*min)?$',
  caseSensitive: false,
);
final _kmText = RegExp(r'^(\d+(?:\.\d+)?)\s*km$', caseSensitive: false);

/// A store offer as the API writes it ("9% OFF") or as a favourite was saved
/// in any app language, before or after "Up to" was added.
final _offTexts = [
  RegExp(r'^(?:up to\s+)?(\d+(?:\.\d+)?)\s*%\s*off$', caseSensitive: false),
  RegExp(r"^(?:jusqu['’]à\s+)?-\s*(\d+(?:\.\d+)?)\s*%$", caseSensitive: false),
  RegExp(r'^خصم\s+(?:حتى\s+)?(\d+(?:\.\d+)?)\s*%$'),
];

/// The API's ready-made card texts ("14-19 min", "11 h 27 min", "1.2 Km",
/// "9% OFF") are English only; rebuilds the plain ones in the app's language
/// and leaves any other text as it is. For stores only: a percentage becomes
/// "Up to 9% OFF" ([storeOffLabel]).
String localizedStoreText(Object? text) {
  final value = (text ?? '').toString().trim();
  final hours = _hoursText.firstMatch(value);
  if (hours != null) return hoursLabel(hours.group(1)!, hours.group(2));
  final min = _minText.firstMatch(value);
  if (min != null) return minLabel(min.group(1)!.replaceAll(' ', ''));
  final km = _kmText.firstMatch(value);
  if (km != null) return kmLabel(km.group(1)!);
  for (final pattern in _offTexts) {
    final off = pattern.firstMatch(value);
    if (off != null) return storeOffLabel(off.group(1)!);
  }
  return value;
}

/// "1 item" / "3 items" in the app language (the plural key alone read
/// "1 items" / "1 articles").
String itemsCountLabel(Object count) {
  final n = int.tryParse('$count');
  return (n == 1 ? 'orders_items_count_one' : 'orders_items_count').trParams({
    'count': '$count',
  });
}

/// A rating as the cards show it: "4.7", "5"; the API sometimes sends
/// "4.666667". Empty when there is none.
String ratingLabel(Object? value) {
  final n = double.tryParse('${value ?? ''}'.trim());
  if (n == null) return '${value ?? ''}'.trim();
  final one = n.toStringAsFixed(1);
  return one.endsWith('.0') ? one.substring(0, one.length - 2) : one;
}

/// A date without the time, as Figma shows subscription dates: "Today",
/// "Tomorrow", else "06 Nov 2026" with the month in the app language.
/// '2026-11-06', '2026-11-06 08:00:00' and '06-Nov-2026' all work; any other
/// text is returned unchanged. [now] is for tests.
String readableDay(Object? raw, {DateTime? now}) {
  final text = '${raw ?? ''}'.trim();
  final time = DateTime.tryParse(text) ?? _dayMonYear(text);
  if (time == null) return text;
  final today = now ?? DateTime.now();
  final diff = DateTime(
    time.year,
    time.month,
    time.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (diff == 0) return 'svc_today'.tr;
  if (diff == 1) return 'svc_tomorrow'.tr;
  // The left-to-right mark goes before the year, after the space: after the
  // month it joined the space to the year and Arabic showed "ديسمبر2026".
  final month = 'svc_month_${time.month}'.tr;
  final lrm = String.fromCharCode(0x200E);
  return '${time.day.toString().padLeft(2, '0')} $month $lrm${time.year}';
}

/// "06-Nov-2026" (the subscriptions' start_date / end_date) as a date.
DateTime? _dayMonYear(String text) {
  final match = RegExp(r'^(\d{1,2})-([A-Za-z]{3})-(\d{4})$').firstMatch(text);
  if (match == null) return null;
  const months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec',
  ];
  final month = months.indexOf(match.group(2)!.toLowerCase()) + 1;
  if (month == 0) return null;
  return DateTime(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
  );
}

/// '2026-11-02 12:22:12' → '02 Nov 2026, 12:22 PM' with the month in the app
/// language (as order details); any other text is returned unchanged.
String readableDateTime(Object? raw) {
  final text = '${raw ?? ''}'.trim();
  // The server's "2026-11-12 10:26:04" is UTC without a zone (its ISO twin
  // ends in +00:00); it was shown as the phone's time. Same in Mauritania
  // (UTC+0), wrong on a phone in another zone.
  final utc = _serverUtc.hasMatch(text);
  final parsed = DateTime.tryParse(
    utc ? '${text.replaceFirst(' ', 'T')}Z' : text,
  );
  if (parsed == null) return text;
  // Mauritania time (UTC): a UTC DateTime's fields are the Nouakchott clock.
  return '$_dateIsolate${_dateTimeText(parsed)}$_pdi';
}

final _serverUtc = RegExp(r'^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$');

/// "12 Nov 2026, 03:56 PM" with the month and AM/PM in the app language,
/// without the isolate (for building ranges).
String _dateTimeText(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final month = 'svc_month_${time.month}'.tr;
  final date = '${two(time.day)} $month ${time.year}, ';
  // French writes the 24-hour clock ("15:56"), not "03:56 PM".
  if (apiLanguageCode() == 'fr') {
    return '$date${two(time.hour)}:${two(time.minute)}';
  }
  return '$date${two(hour)}:${two(time.minute)} '
      '${(time.hour < 12 ? 'pw_am' : 'pw_pm').tr}';
}

/// An ISO 8601 time with an offset ("2026-11-03T10:00:00+00:00") shown like
/// [readableDateTime]; '' when it isn't a time. In Mauritania time (UTC),
/// whatever the phone's time zone is, like the order and booking details (the
/// grocery detail and tracking used the phone's zone while the restaurant
/// detail showed the server's clock). [utc]: false gives the phone's zone.
String readableIsoTime(Object? raw, {bool utc = true}) {
  final time = DateTime.tryParse('${raw ?? ''}'.trim());
  if (time == null) return '';
  final shown = utc ? time.toUtc() : time.toLocal();
  return readableDateTime(shown.toIso8601String());
}

/// The "opens at" text of a closed store. The API sends a clock time
/// ("10 AM") or, for a store closed until another day, an ISO time such as
/// "2026-12-03T00:00:00+00:00": that one is shown as "03 Dec 2026, 12:00 AM" in
/// Mauritania time (UTC) instead of the raw text. Anything else is unchanged.
String openingTimeLabel(String raw) {
  final text = raw.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(text)) return text;
  final time = DateTime.tryParse(text);
  if (time == null) return text;
  return readableDateTime(time.toUtc().toIso8601String());
}

/// A server time: "2026-11-07 06:00:02" is UTC without a zone (its ISO
/// twins end in +00:00), so it is read as UTC; ISO times keep their offset.
/// In the phone's time zone; null when it isn't a time.
DateTime? parseServerTime(Object? raw) {
  final text = '${raw ?? ''}'.trim();
  final utc = _serverUtc.hasMatch(text);
  return DateTime.tryParse(
    utc ? '${text.replaceFirst(' ', 'T')}Z' : text,
  )?.toLocal();
}

final _clock12 = RegExp(r'^(\d{1,2}):(\d{2})\s*([AaPp][Mm])$');

/// A server clock time ("11:59 PM", English) as the app language writes
/// it: "23:59" in French, "11:59 م" in Arabic. Anything else unchanged.
String clockLabel(String raw) {
  final text = raw.trim();
  final match = _clock12.firstMatch(text);
  if (match == null) return text;
  final hour = int.parse(match.group(1)!);
  final minute = match.group(2)!;
  final pm = match.group(3)!.toUpperCase() == 'PM';
  switch (apiLanguageCode()) {
    case 'fr':
      final h24 = hour % 12 + (pm ? 12 : 0);
      return '${h24.toString().padLeft(2, '0')}:$minute';
    case 'ar':
      return '$_lri$hour:$minute$_pdi ${(pm ? 'pw_pm' : 'pw_am').tr}';
    default:
      return text;
  }
}

final _slotRange = RegExp(
  r'^(\d{1,2})(?::00)?\s*[–-]\s*(\d{1,2})(?::00)?\s*([AaPp][Mm])$',
);

/// A delivery slot value ("8–10 AM", "12 - 2 PM", "Late night"; the English
/// value is what the server gets) as the app language writes it: unchanged
/// in English, "12h–14h" in French, "8–10 ص" in Arabic. One meridiem covers
/// the range, so "10–12 PM" is 10 AM to noon. Anything else is returned as
/// it is.
String slotRangeLabel(String slot) {
  final text = slot.trim();
  if (text.toLowerCase() == 'late night') return 'pw_late_night'.tr;
  final match = _slotRange.firstMatch(text);
  if (match == null) return text;
  final a = int.parse(match.group(1)!);
  final b = int.parse(match.group(2)!);
  final pm = match.group(3)!.toUpperCase() == 'PM';
  final end = b == 12 ? 12 : b % 12 + (pm ? 12 : 0);
  var start = a % 12 + (pm ? 12 : 0);
  if (start > end) start = a % 12;
  switch (apiLanguageCode()) {
    case 'fr':
      return '${start}h–${end}h';
    case 'ar':
      return '$_lri$a–$b$_pdi ${(pm ? 'pw_pm' : 'pw_am').tr}';
    default:
      return '$a–$b ${pm ? 'PM' : 'AM'}';
  }
}

/// A closed store's next opening (`opens_at`, ISO 8601 with offset, #185)
/// for "Opens …": the time alone when it is today on the phone ("10:00 AM",
/// "10:00" in French), else the day and time ("14 Nov, 10:00 AM"). '' when
/// there is none; any other text is returned as it is. [now] is for tests.
String opensAtLabel(Object? raw, {DateTime? now}) {
  final text = '${raw ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return '';
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  final time = parsed.toLocal();
  final today = now ?? DateTime.now();
  final full = _dateTimeText(time);
  final clock = full.split(', ').last;
  final sameDay =
      time.year == today.year &&
      time.month == today.month &&
      time.day == today.day;
  if (sameDay) return '$_dateIsolate$clock$_pdi';
  // "14 Nov 2026, 10:00 AM" without the year.
  final day = full.split(', ').first.replaceFirst(' ${time.year}', '');
  return '$_dateIsolate$day, $clock$_pdi';
}

// Left-to-right isolate around a time range (U+2066 … U+2069).
final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);

/// Opens the isolate around a date or time: right to left in Arabic (U+2067),
/// where the month and the AM/PM are Arabic words. Forced left to right, the
/// year and the time changed places.
String get _dateIsolate =>
    apiLanguageCode() == 'ar' ? String.fromCharCode(0x2067) : _lri;

/// A booking window from the API (`{start_iso, end_iso, …}`, #169) in
/// Mauritania time (UTC): "12 Nov 2026, 08:00 AM – 10:00 AM" (the end date is
/// repeated only when it's another day). '' when there is no window.
String readableWindow(Object? window) {
  if (window is! Map) return '';
  final start = DateTime.tryParse('${window['start_iso'] ?? ''}'.trim());
  if (start == null) return '';
  // Booking slots are shown in Mauritania time (UTC), not the phone's zone.
  final localStart = start.toUtc();
  final from = _dateTimeText(localStart);
  final end = DateTime.tryParse('${window['end_iso'] ?? ''}'.trim());
  if (end == null) return '$_dateIsolate$from$_pdi';
  final localEnd = end.toUtc();
  final sameDay =
      localStart.year == localEnd.year &&
      localStart.month == localEnd.month &&
      localStart.day == localEnd.day;
  final to = _dateTimeText(localEnd);
  // Isolated, so the text around it can't reorder the times and the "–".
  return '$_dateIsolate$from – ${sameDay ? to.split(', ').last : to}$_pdi';
}

const _englishMonths = [
  'jan',
  'feb',
  'mar',
  'apr',
  'may',
  'jun',
  'jul',
  'aug',
  'sep',
  'oct',
  'nov',
  'dec',
];

/// Order timeline times come as "03 Nov 2026 10:00 AM" (or with a comma
/// after the year); shown like [readableDateTime], with the month in the app
/// language. Anything else is returned as it is.
String readableServerTime(Object? raw) {
  final text = '${raw ?? ''}'.trim();
  final match = RegExp(
    r'^(\d{1,2}) ([A-Za-z]{3}) (\d{4}),? (\d{1,2}):(\d{2}) ?([AaPp][Mm])$',
  ).firstMatch(text);
  if (match == null) return text;
  final month = _englishMonths.indexOf(match.group(2)!.toLowerCase()) + 1;
  if (month == 0) return text;
  var hour = int.parse(match.group(4)!) % 12;
  if (match.group(6)!.toUpperCase() == 'PM') hour += 12;
  final time = DateTime(
    int.parse(match.group(3)!),
    month,
    int.parse(match.group(1)!),
    hour,
    int.parse(match.group(5)!),
  );
  return readableDateTime(time.toIso8601String());
}

/// A server row's `name_<language>`, English when that is empty.
String localizedName(Map row, [String key = 'name']) {
  final local = '${row['${key}_${apiLanguageCode()}'] ?? ''}'.trim();
  return local.isNotEmpty ? local : '${row['${key}_en'] ?? ''}'.trim();
}

/// The server writes a booking's status in English ("In Progress"): the same
/// in the app language. An unknown one is returned as it is.
String bookingStatusLabel(int status, String label) {
  if (status == 9) return 'orders_status_completed'.tr;
  if (status == 10) return 'core_status_10'.tr;
  return switch (label.trim().toLowerCase()) {
    'new' || 'new bookings' || 'new orders' => 'core_status_1'.tr,
    'accepted' => 'core_status_2'.tr,
    'preparing' => 'core_status_3'.tr,
    'ready' => 'core_status_4'.tr,
    'arrived' => 'svc_status_arrived'.tr,
    'on the way' => 'svc_status_on_the_way'.tr,
    'waiting for pickup' => 'svc_status_waiting_pickup'.tr,
    'waiting for vehicle' => 'svc_status_waiting_vehicle'.tr,
    'in progress' => 'svc_status_in_progress'.tr,
    'ready for delivery' => 'svc_status_ready_delivery'.tr,
    'ready for pickup' => 'svc_status_ready_pickup'.tr,
    _ => label,
  };
}

/// Where a car is washed, from the server's English text ("At Home"); an
/// address is returned as it is.
String bookingPlaceLabel(String place) => switch (place.trim()) {
  'At Home' => 'car_wash_at_home'.tr,
  'At Workplace' => 'car_wash_at_workplace'.tr,
  'At Another Address' => 'car_wash_at_other'.tr,
  'At Wash Station' => 'car_wash_at_station'.tr,
  'At Home/Workplace' =>
    '${'car_wash_at_home'.tr} / ${'car_wash_at_workplace'.tr}',
  _ => place,
};

/// The delivery charge a store row carries (client meeting 7 Dec 2026):
/// "Free delivery", "50 MRU" or "5% delivery"; '' when the server sent
/// nothing (older server, or the distance is unknown).
String deliveryFeeLabel(Map raw) {
  if (raw['free_delivery'] == true) return 'core_free_delivery'.tr;
  final fee = num.tryParse('${raw['delivery_fee'] ?? ''}');
  if (fee != null) {
    return fee <= 0 ? 'core_free_delivery'.tr : mruMoney(fee);
  }
  final percent = num.tryParse('${raw['delivery_fee_percent'] ?? ''}');
  if (percent != null && percent > 0) {
    return 'core_delivery_percent'.trParams({
      'percent': percent == percent.roundToDouble()
          ? '${percent.toInt()}'
          : '$percent',
    });
  }
  return '';
}
