import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:saimpex_v2/l10n/app_translations.dart';
import 'package:saimpex_v2/utils/currency.dart';

/// The currency follows the app language: MRU in English and French,
/// أوقية in Arabic, wherever the price comes from.
void main() {
  setUpAll(() => Get.addTranslations(AppTranslations().keys));

  test('English and French show MRU', () {
    for (final code in ['en', 'fr']) {
      Get.locale = Locale(code);
      expect(mruAmount(260), '260 MRU');
      expect(mruUnit(), 'MRU');
      expect(localizeMru('MRU 260'), '260 MRU');
    }
  });

  test('Arabic shows أوقية, also for server texts', () {
    Get.locale = const Locale('ar');
    // The amount (with any sign) is kept left to right inside the line.
    String ar(String amount) =>
        '${String.fromCharCode(0x2066)}$amount${String.fromCharCode(0x2069)} أوقية';
    expect(mruAmount(260), ar('260'));
    expect(mruAmount('—'), ar('—'));
    expect(signedMru('+', 100), ar('+100'));
    expect(mruUnit(), 'أوقية');
    expect(localizeMru('260 MRU'), ar('260'));
    expect(localizeMru('MRU 260.50'), ar('260.50'));
    expect(localizeMru('Starts at 50 MRU'), 'Starts at 50 أوقية');
    expect(localizeMru('Free'), 'Free');
  });

  // FIN-07: 374.50 was shown as 375 and a 41.50 tax as 42.
  test('decimals are kept: 374.50 is not 375, 41.50 is not 42', () {
    Get.locale = const Locale('en');
    expect(moneyText(374.5), '374.50');
    expect(moneyText(364.5), '364.50');
    expect(moneyText(41.5), '41.50');
    expect(moneyText(375), '375');
    expect(moneyText(375.0), '375');
    expect(mruMoney(374.5), '374.50 MRU');
    expect(mruMoney(41.5), '41.50 MRU');
    expect(mruMoney(1250), '1250 MRU');
  });

  test('Arabic keeps the decimals inside the left-to-right amount', () {
    Get.locale = const Locale('ar');
    expect(
      mruMoney(374.5),
      '${String.fromCharCode(0x2066)}374.50${String.fromCharCode(0x2069)} أوقية',
    );
  });

  // #236 kept decimals in price texts; reading only the digits gave 37450.
  test('parseMoney reads a price text back with its decimals', () {
    for (final code in ['en', 'fr', 'ar']) {
      Get.locale = Locale(code);
      expect(parseMoney(mruMoney(374.5)), 374.5);
      expect(parseMoney(mruMoney(310)), 310);
    }
    expect(parseMoney('1,250.50 MRU'), 1250.5);
    expect(parseMoney('—'), 0);
    expect(parseMoney(null), 0);
    expect(parseMoney('', orElse: 50), 50);
  });

  test('a discount is a deduction, and no discount gives no line', () {
    Get.locale = const Locale('en');
    expect(discountText(5), '-5 MRU');
    expect(discountText('12.50'), '-12.50 MRU');
    for (final none in [0, '0.00', '', null]) {
      expect(discountText(none), isNull);
    }
    Get.locale = const Locale('ar');
    expect(discountText(5), signedMru('-', 5));
  });
}
