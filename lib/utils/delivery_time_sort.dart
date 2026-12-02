import '../core/network/api_message.dart';

/// Store cards fastest first, by the API's numeric `delivery_time_min`, then
/// `delivery_time_max` ("10-15 min" before "14-19 min"). Cards without a time
/// go last; equal times keep the server's order (rating, then distance).
List<Map<String, dynamic>> sortByDeliveryTime(
  List<Map<String, dynamic>> cards,
) {
  int minutes(Map<String, dynamic> card, String key) {
    final raw = asJsonMap(card['raw']) ?? card;
    final value = int.tryParse('${raw[key] ?? card[key] ?? ''}');
    return value == null || value <= 0 ? 1 << 30 : value;
  }

  final indexed = cards.indexed.toList();
  indexed.sort((a, b) {
    final byMin = minutes(
      a.$2,
      'delivery_time_min',
    ).compareTo(minutes(b.$2, 'delivery_time_min'));
    if (byMin != 0) return byMin;
    final byMax = minutes(
      a.$2,
      'delivery_time_max',
    ).compareTo(minutes(b.$2, 'delivery_time_max'));
    if (byMax != 0) return byMax;
    return a.$1.compareTo(b.$1);
  });
  return [for (final entry in indexed) entry.$2];
}
