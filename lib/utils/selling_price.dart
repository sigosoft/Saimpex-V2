double _amount(dynamic value) {
  final match = RegExp(r'\d+(\.\d+)?').firstMatch('${value ?? ''}');
  return match == null ? 0 : double.parse(match.group(0)!);
}

/// What the customer pays: the discount price only when it is below the price.
/// Stores have saved discounts above the price (a 200 MRU burger showed and
/// charged 900); the server charges the lower of the two.
double sellingPriceOf(dynamic price, dynamic discountPrice) {
  final regular = _amount(price);
  final discount = _amount(discountPrice);
  if (discount <= 0) return regular;
  return regular <= 0 || discount < regular ? discount : regular;
}
