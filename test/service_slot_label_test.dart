import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:saimpex_v2/l10n/app_locale.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/views/services/service_booking_submit.dart';
import 'package:saimpex_v2/views/services/service_slots_mixin.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // The slot sheets give "10-12 PM"; six screens used to turn that into
  // "10:00 PM - 12:00 PM" and book a night-time slot.
  test('one AM/PM suffix: a start before a 12 o\'clock end is morning', () {
    expect(formatServiceSlotLabel('10-12 PM'), '10:00 AM - 12:00 PM');
    expect(formatServiceSlotLabel('8-10 AM'), '8:00 AM - 10:00 AM');
    expect(formatServiceSlotLabel('2-4 PM'), '2:00 PM - 4:00 PM');
    expect(formatServiceSlotLabel('11-1 PM'), '11:00 AM - 1:00 PM');
    expect(formatServiceSlotLabel('8:00-10:00 AM'), '8:00 AM - 10:00 AM');
  });

  test('the booked window for "10-12 PM" starts at 10:00', () {
    final window = serviceSlotWindow(
      DateTime(2026, 11, 13),
      formatServiceSlotLabel('10-12 PM'),
    );
    expect(window?.$1, '2026-11-13 10:00:00');
    expect(window?.$2, '2026-11-13 12:00:00');
  });

  final ten = DateTime(2026, 11, 13, 10);
  final noon = DateTime(2026, 11, 13, 12);

  test('the picker label says AM and PM when they differ', () {
    expect(serviceSlotLabel(ten, noon), '10 AM-12 PM');
    expect(serviceSlotLabel(DateTime(2026, 11, 13, 8, 30), ten), '8:30-10 AM');
    expect(
      serviceSlotLabel(DateTime(2026, 11, 13, 14), DateTime(2026, 11, 13, 16)),
      '2-4 PM',
    );
  });

  // Every slot the server can send must come back as the same times.
  test('a picked slot books the times it was made from', () {
    String wire(DateTime time) => '$time'.substring(0, 19);
    final midnight = DateTime(2026, 11, 13);
    for (var from = 0; from < 48; from++) {
      for (final length in [60, 90, 120, 180]) {
        final start = midnight.add(Duration(minutes: from * 30));
        final end = start.add(Duration(minutes: length));
        if (end.isAfter(DateTime(2026, 11, 14))) continue;
        final label = formatServiceSlotLabel(serviceSlotLabel(start, end));
        expect(serviceSlotWindow(midnight, label), (
          wire(start),
          wire(end),
        ), reason: label);
      }
    }
  });

  test('the picker shows the slot in the app language', () async {
    Get.addTranslations(AppTranslations().keys);
    final shown = <String, String>{};
    for (final language in ['en', 'fr', 'ar']) {
      // Not AppLocale.change: Get.updateLocale needs a running app.
      SharedPreferences.setMockInitialValues({'app_language': language});
      await AppLocale.load();
      Get.locale = Locale(language);
      shown[language] = serviceSlotText(ten, noon);
    }
    expect(shown, {'en': '10 AM-12 PM', 'fr': '10h-12h', 'ar': '10 ص-12 م'});
  });
}
