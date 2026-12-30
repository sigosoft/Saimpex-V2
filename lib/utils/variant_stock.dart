/// Stock rules for grocery and local store sizes (LOCAL-01).
library;

/// True when a size can be ordered: it has stock and the vendor has not marked
/// it out of stock (`available_status` 2). A response without that field only
/// has the stock number to go by.
bool variantInStock(Map<String, dynamic> raw) {
  final stock = num.tryParse('${raw['stock'] ?? ''}') ?? 0;
  final status = raw['available_status'];
  return stock > 0 && (status == null || '$status' == '1');
}

/// Index of the first size that can be ordered, or -1 when all are sold out.
int firstInStockVariant(List<Map<String, dynamic>> variants) =>
    variants.indexWhere((v) => v['inStock'] == true);

/// The most of one size the server accepts: the lower of `quantity_allowed`
/// and the stock left. Null when neither is known.
int? maxVariantQuantity(Map<String, dynamic> variant) {
  int? positive(dynamic value) {
    final number = int.tryParse('$value');
    return number != null && number >= 1 ? number : null;
  }

  final raw = variant['raw'];
  final allowed = positive(raw is Map ? raw['quantity_allowed'] : null);
  final stock = positive(variant['stock']);
  if (allowed == null || stock == null) return allowed ?? stock;
  return allowed < stock ? allowed : stock;
}
