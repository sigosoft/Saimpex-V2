import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/storage/session_store.dart';
import '../views/services/car_wash_add_vehicles_sheet.dart';

/// The car wash vehicles a customer added, kept on the phone per account so
/// they are still there after a restart (BUG-049). The API has no customer
/// vehicles endpoint, so a new phone or a reinstall starts empty.
class SavedVehicles {
  SavedVehicles._();

  static String? get _key {
    if (!Get.isRegistered<SessionStore>()) return null;
    final user = Get.find<SessionStore>().readUser();
    return user == null ? null : 'car_wash_vehicles_${user.id}';
  }

  static Future<List<CarWashAddedVehicle>> load() async {
    final key = _key;
    if (key == null) return [];
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final row in decoded)
          if (row is Map && '${row['plate'] ?? ''}'.trim().isNotEmpty)
            CarWashAddedVehicle(
              label: '${row['label'] ?? ''}',
              image: '${row['image'] ?? ''}',
              price: row['price'] is int ? row['price'] as int : 0,
              plateNumber: '${row['plate']}',
            ),
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<CarWashAddedVehicle> vehicles) async {
    final key = _key;
    if (key == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode([
        for (final vehicle in vehicles)
          {
            'label': vehicle.label,
            'image': vehicle.image,
            'price': vehicle.price,
            'plate': vehicle.plateNumber,
          },
      ]),
    );
  }
}
