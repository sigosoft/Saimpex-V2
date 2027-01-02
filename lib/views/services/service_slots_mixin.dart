import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controllers/service_booking_draft.dart';
import '../../core/network/api_message.dart';
import '../../models/service_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/app_fonts.dart';
import 'service_booking_submit.dart' show mauritaniaNow;

/// One bookable time window of a provider on a day.
class ServiceSlot {
  const ServiceSlot({
    required this.label,
    required this.text,
    required this.available,
  });

  /// "10 AM-12 PM", always in English: what [formatServiceSlotLabel] and the
  /// booking read. Not for the screen, see [text].
  final String label;

  /// The slot as the picker shows it, in the app language.
  final String text;

  /// False when the provider is full or the time has passed.
  final bool available;
}

/// "10" or "8:30" on a 12-hour clock.
String _clock12(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return time.minute == 0
      ? '$hour'
      : '$hour:${time.minute.toString().padLeft(2, '0')}';
}

/// "8:30-10 AM" for 8:30–10:00, "10 AM-12 PM" for 10:00–12:00: AM/PM on both
/// times when they differ.
String serviceSlotLabel(DateTime start, DateTime end) =>
    _slotRange12(start, end, am: 'AM', pm: 'PM');

String _slotRange12(
  DateTime start,
  DateTime end, {
  required String am,
  required String pm,
}) {
  final startHalf = start.hour >= 12 ? pm : am;
  final endHalf = end.hour >= 12 ? pm : am;
  return startHalf == endHalf
      ? '${_clock12(start)}-${_clock12(end)} $endHalf'
      : '${_clock12(start)} $startHalf-${_clock12(end)} $endHalf';
}

/// The slot in the app language: "10 AM-12 PM", "10h-12h" in French,
/// "10 ص-12 م" in Arabic.
String serviceSlotText(DateTime start, DateTime end) {
  switch (apiLanguageCode()) {
    case 'fr':
      String part(DateTime time) => time.minute == 0
          ? '${time.hour}h'
          : '${time.hour}h${time.minute.toString().padLeft(2, '0')}';
      return '${part(start)}-${part(end)}';
    case 'ar':
      return _slotRange12(start, end, am: 'pw_am'.tr, pm: 'pw_pm'.tr);
    default:
      return serviceSlotLabel(start, end);
  }
}

/// True when a slot starting at [start] has not begun yet. Slots are on the
/// server's clock (Mauritania), so a phone in another time zone must not close
/// them by its own clock.
bool serviceSlotStillAhead(DateTime start) => start.isAfter(mauritaniaNow());

/// The day's slots of the provider being booked (ServiceBookingDraft),
/// from `customer/serviceSlots`: the provider's own windows, which are full,
/// and whether it's closed that day. The slot sheets used to offer four
/// fixed windows on every day, also past ones and on closed days.
mixin ServiceSlotsMixin<T extends StatefulWidget> on State<T> {
  List<ServiceSlot> slots = const [];
  bool slotsLoading = false;
  bool dayClosed = false;
  String? slotsError;
  int _request = 0;
  DateTime? _slotsDate;

  /// Whose slots to load. A booking being moved has its own provider; the
  /// draft holds the one last browsed, or none after the app is reopened.
  int? get slotsVendorId => ServiceBookingDraft.vendorId;

  /// Call from build with the selected day: loads its slots once per day.
  void ensureSlotsFor(DateTime date) {
    if (_slotsDate == date) return;
    _slotsDate = date;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) loadSlots(date);
    });
  }

  Future<void> loadSlots(DateTime date) async {
    final request = ++_request;
    final vendorId = slotsVendorId;
    setState(() {
      slots = const [];
      slotsLoading = true;
      dayClosed = false;
      slotsError = null;
    });
    if (vendorId == null || !Get.isRegistered<ServiceRepository>()) {
      setState(() {
        slotsLoading = false;
        slotsError = 'svc_choose_service_again'.tr;
      });
      return;
    }
    String two(int value) => value.toString().padLeft(2, '0');
    try {
      final raw = await Get.find<ServiceRepository>().fetchSlots(
        vendorId: vendorId,
        language: apiLanguageCode(),
        date: '${date.year}-${two(date.month)}-${two(date.day)}',
      );
      if (!mounted || request != _request) return;
      final data = asJsonMap(raw) ?? const <String, dynamic>{};
      final loaded = <ServiceSlot>[];
      final list = data['slots'];
      if (list is List) {
        for (final entry in list) {
          final row = asJsonMap(entry);
          final start = DateTime.tryParse('${row?['start'] ?? ''}');
          final end = DateTime.tryParse('${row?['end'] ?? ''}');
          if (row == null || start == null || end == null) continue;
          loaded.add(
            ServiceSlot(
              label: serviceSlotLabel(start, end),
              text: serviceSlotText(start, end),
              available:
                  row['available'] != false && serviceSlotStillAhead(start),
            ),
          );
        }
      }
      setState(() {
        slots = loaded;
        dayClosed = data['closed'] == true;
        slotsLoading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        slotsLoading = false;
        slotsError = 'svc_slots_load_failed'.tr;
      });
    }
  }

  /// A chip's time, shrunk when a long one ("10:30 AM-12:30 PM") doesn't fit:
  /// cutting it would hide the AM/PM.
  Widget buildSlotText(int index) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      slots[index].text,
      maxLines: 1,
      style: AppFonts.outfit(
        color: const Color(0xFF1A1A1A),
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  /// The slot chips two per row, or why there are none.
  Widget buildSlotGrid(Widget Function(int index) chip) {
    if (slotsLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: Color(0xFFFF5216),
            ),
          ),
        ),
      );
    }
    final message =
        slotsError ??
        (dayClosed
            ? 'svc_slots_closed_day'.tr
            : slots.every((slot) => !slot.available)
            ? 'svc_slots_none_left'.tr
            : null);
    return Column(
      children: [
        for (var i = 0; i < slots.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: chip(i)),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < slots.length
                    ? chip(i + 1)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
        if (message != null)
          Padding(
            padding: EdgeInsets.only(top: slots.isEmpty ? 4 : 12),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: AppFonts.outfit(
                color: const Color(0xFF8C7D73),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}
