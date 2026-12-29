import 'package:get/get.dart' show Trans;

/// Amount with the currency in the app language: "260 MRU" in English and
/// French, "260 أوقية" in Arabic (translation key `mru`).
String mruAmount(Object? amount) => 'mru'.trParams({'amount': '$amount'});

/// An amount as the server sent it, never rounded: whole amounts have no
/// decimals ("207"), others show two ("207.05").
String moneyText(num value) => value == value.roundToDouble()
    ? '${value.toInt()}'
    : value.toStringAsFixed(2);

/// [mruAmount] of [value] with its decimals kept ("207.05 MRU").
String mruMoney(num value) => mruAmount(moneyText(value));

final _number = RegExp(r'\d+(?:\.\d+)?');

/// The number in a price text ("374.50 MRU" gives 374.5), or [orElse] when
/// there is none. Keeping only the digits read "374.50" as 37450.
num parseMoney(String? text, {num orElse = 0}) {
  final match = _number.firstMatch((text ?? '').replaceAll(',', ''));
  return match == null ? orElse : num.parse(match.group(0)!);
}

/// The currency name alone in the app language ("MRU" / "أوقية").
String mruUnit() => mruAmount('')
    .replaceAll(
      RegExp('[${String.fromCharCode(0x2066)}${String.fromCharCode(0x2069)}]'),
      '',
    )
    .trim();

/// "+100 MRU" / "-50 MRU" with the sign next to the number in every
/// language (in Arabic a sign written before the whole text moved to the
/// other side: "100+ أوقية").
String signedMru(String sign, Object? amount) => mruAmount('$sign$amount');

final _codeAfter = RegExp(
  r'^\s*([-+]?[\d.,]+)\s*MRU\s*$',
  caseSensitive: false,
);
final _codeBefore = RegExp(
  r'^\s*MRU\s*([-+]?[\d.,]+)\s*$',
  caseSensitive: false,
);
final _code = RegExp(r'\bMRU\b', caseSensitive: false);

/// A price text the server sent ("260 MRU", "MRU 260") in the app language.
/// Text with no "MRU" in it is returned as it is.
String localizeMru(String text) {
  final after = _codeAfter.firstMatch(text) ?? _codeBefore.firstMatch(text);
  if (after != null) return mruAmount(after.group(1));
  return text.replaceAll(_code, mruUnit());
}

/// An order's discount as a deduction ("-5 MRU"), or null when there is none,
/// so the Discount line only shows when it explains the total.
String? discountText(dynamic value) {
  final amount = num.tryParse('${value ?? ''}') ?? 0;
  return amount > 0 ? signedMru('-', moneyText(amount)) : null;
}
