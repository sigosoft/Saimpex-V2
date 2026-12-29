// LOCAL-01: an item or size with no stock can't be ordered (grocery and local
// store pages share these rules).

import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/utils/variant_stock.dart';

void main() {
  test('a size needs stock and must not be marked out of stock', () {
    expect(variantInStock({'stock': 0, 'available_status': 1}), isFalse);
    expect(variantInStock({'stock': '0'}), isFalse);
    expect(variantInStock({'stock': null}), isFalse);
    expect(variantInStock({'stock': 9, 'available_status': 2}), isFalse);
    expect(variantInStock({'stock': 9, 'available_status': '2'}), isFalse);
    expect(variantInStock({'stock': 9, 'available_status': 1}), isTrue);
    // A server that doesn't send the mark yet: the stock number decides.
    expect(variantInStock({'stock': '9'}), isTrue);
  });

  test('the size sheet opens on a size that can be ordered', () {
    expect(
      firstInStockVariant([
        {'inStock': false},
        {'inStock': true},
      ]),
      1,
    );
    expect(
      firstInStockVariant([
        {'inStock': false},
      ]),
      -1,
    );
  });

  test('the quantity stops at the stock left, not only at the maximum', () {
    int? max(Object? allowed, Object? stock) => maxVariantQuantity({
      'stock': stock,
      'raw': {'quantity_allowed': allowed},
    });
    expect(max(5, 2), 2);
    expect(max('5', 992), 5);
    expect(max(null, 7), 7);
    expect(max(null, 0), isNull);
  });
}
