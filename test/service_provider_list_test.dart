// CAT-02: laundry, car wash and home cleaning list the providers near the
// delivery address, so a new address must load them again.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:saimpex_v2/controllers/select_location_controller.dart';
import 'package:saimpex_v2/models/service_repository.dart';
import 'package:saimpex_v2/views/services/service_provider_list.dart';

class _FakeServices extends Fake implements ServiceRepository {
  @override
  Future<List<Map<String, String>>> fetchProviders({
    required String vertical,
    double? latitude,
    double? longitude,
    int? page,
    int? limit,
    required String language,
  }) async => [
    {'name': 'Provider at $latitude'},
  ];
}

void main() {
  tearDown(Get.reset);

  testWidgets('a new delivery address reloads the providers', (tester) async {
    Get.put<ServiceRepository>(_FakeServices());
    SelectLocationController.selectedLatitude = 18.0;
    await tester.pumpWidget(
      GetMaterialApp(
        home: ServiceProviderList(
          vertical: ServiceRepository.laundry,
          cardBuilder: (provider) => Text(provider['name']!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Provider at 18.0'), findsOneWidget);

    SelectLocationController.selectedLatitude = 20.9;
    SelectLocationController.locationChanged();
    await tester.pumpAndSettle();
    expect(find.text('Provider at 20.9'), findsOneWidget);
    expect(find.text('Provider at 18.0'), findsNothing);
  });
}
