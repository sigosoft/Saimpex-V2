// CAT-02: the delivery location filters every store list, so looking around
// on the map must not change it, and the selected category must survive (or
// be dropped cleanly) when the categories reload for another address.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/controllers/select_location_controller.dart';
import 'package:saimpex_v2/utils/category_selection.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void setLocation(String title, double latitude, double longitude) {
    SelectLocationController.selectedTitle = title;
    SelectLocationController.selectedSubtitle = title;
    SelectLocationController.selectedLatitude = latitude;
    SelectLocationController.selectedLongitude = longitude;
  }

  group('map picker', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      setLocation('Nouakchott', 18.0866, -15.9785);
    });

    test('leaving without Continue puts the old location back', () async {
      final page = Completer<dynamic>();
      final picked = SelectLocationController.pick(() => page.future);
      setLocation('Nouadhibou', 20.94, -17.04); // Moved the map.
      page.complete(null); // Back button.

      expect(await picked, isFalse);
      expect(SelectLocationController.selectedTitle, 'Nouakchott');
      expect(SelectLocationController.selectedLatitude, 18.0866);
      expect(SelectLocationController.selectedLongitude, -15.9785);
    });

    test('Continue keeps the new location', () async {
      final picked = SelectLocationController.pick(() async {
        setLocation('Nouadhibou', 20.94, -17.04);
        return true;
      });

      expect(await picked, isTrue);
      expect(SelectLocationController.selectedTitle, 'Nouadhibou');
      expect(SelectLocationController.selectedLatitude, 20.94);
    });

    test('a second tap that opens nothing leaves the location alone', () async {
      final page = Completer<dynamic>();
      final first = SelectLocationController.pick(() => page.future);
      expect(await SelectLocationController.pick(() => null), isFalse);
      setLocation('Nouadhibou', 20.94, -17.04);
      page.complete(true);

      expect(await first, isTrue);
      expect(SelectLocationController.selectedLatitude, 20.94);
    });

    test('a saved location tells the open lists to reload', () {
      final before = SelectLocationController.locationRevision.value;
      SelectLocationController.locationChanged();
      expect(SelectLocationController.locationRevision.value, before + 1);
    });
  });

  group('selected category after the categories reload', () {
    const categories = [
      {'id': 0, 'label': 'All'},
      {'id': 34, 'label': 'Fruits'},
      {'id': 36, 'label': 'Bakery'},
    ];

    test('stays selected at its new position', () {
      expect(selectedCategoryIndex(categories, 36), 2);
    });

    test('goes back to All when it is gone or nothing was selected', () {
      expect(selectedCategoryIndex(categories, 76), 0);
      expect(selectedCategoryIndex(categories, null), 0);
      expect(selectedCategoryIndex(const [], 36), 0);
    });
  });
}
