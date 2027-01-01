import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/models/water_repository.dart';

void main() {
  // WAT-03: "Weekly Once" (plan 4, supplier 68) as dev returned it.
  test('a plan whose product was deleted is not offered', () {
    expect(
      waterPlanHasProduct({
        'plan_id': 4,
        'product_id': 21,
        'product_name_en': null,
        'product_name_ar': null,
        'product_name_fr': null,
      }),
      isFalse,
    );
    expect(waterPlanHasProduct({'plan_id': 1, 'product_id': null}), isFalse);
  });

  test('a plan with its product is offered', () {
    expect(
      waterPlanHasProduct({
        'plan_id': 6,
        'product_id': 20,
        'product_name_en': '19 L Jug Refill',
      }),
      isTrue,
    );
  });
}
