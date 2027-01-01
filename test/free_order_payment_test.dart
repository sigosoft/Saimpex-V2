// LOY-01: an order that points cover fully must not ask for online payment.

import 'package:flutter_test/flutter_test.dart';

import 'package:saimpex_v2/utils/payment_methods.dart';
import 'package:saimpex_v2/utils/wallet_balance.dart';

void main() {
  tearDown(() => PaymentMethods.enabledForTest = null);

  String send(String chosen, num? toPay, {bool cashAllowed = true}) =>
      PaymentMethods.forTotal(chosen, toPay, cashAllowed: cashAllowed);

  test('Online becomes Wallet when nothing is left to pay', () {
    expect(send(paymentTypeOnline, 0), paymentTypeWallet);
    expect(send(paymentTypeOnline, 0, cashAllowed: false), paymentTypeWallet);
  });

  test('Cash replaces it when Wallet is off and cash is allowed', () {
    PaymentMethods.enabledForTest = {paymentTypeOnline, paymentTypeCash};
    expect(send(paymentTypeOnline, 0), paymentTypeCash);
    expect(send(paymentTypeOnline, 0, cashAllowed: false), paymentTypeOnline);
  });

  test('the choice stays when money is due or the total is unknown', () {
    expect(send(paymentTypeOnline, 0.5), paymentTypeOnline);
    expect(send(paymentTypeOnline, null), paymentTypeOnline);
  });

  test('other methods are never changed', () {
    for (final type in [
      paymentTypeCash,
      paymentTypeWallet,
      paymentTypePayAfterDelivery,
    ]) {
      expect(send(type, 0), type);
    }
  });
}
