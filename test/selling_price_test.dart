import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/utils/selling_price.dart';

void main() {
  test('a discount above the price is never what the customer pays', () {
    expect(sellingPriceOf('200.00', '900.00'), 200);
    expect(sellingPriceOf('250.00', '150.00'), 150);
    expect(sellingPriceOf(80, null), 80);
    expect(sellingPriceOf(80, 0), 80);
    expect(sellingPriceOf('100.00 MRU', '80.50 MRU'), 80.5);
    expect(sellingPriceOf(null, 60), 60);
    expect(sellingPriceOf(null, null), 0);
  });
}
