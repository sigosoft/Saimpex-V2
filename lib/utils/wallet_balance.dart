import 'package:get/get.dart';

import '../controllers/home_controller.dart';
import '../models/wallet_repository.dart';
import 'api_language.dart';

/// Payment type the API takes for each payment option.
const paymentTypeCash = '1';
const paymentTypeOnline = '2';
const paymentTypeWallet = '3';

/// Pay After Delivery: only offered when `customer/payAfterDelivery` says
/// `can_use`. The driver collects nothing; the customer pays later.
const paymentTypePayAfterDelivery = '4';

/// The wallet balance the home screen loads ("1,250 MRU"); "—" until loaded.
String walletBalanceAmount() {
  if (!Get.isRegistered<HomeController>()) return '—';
  final label = Get.find<HomeController>().walletLabel.trim();
  return label.isEmpty ? '—' : label;
}

/// "Balance: 1,250 MRU" under the SAIMPEX Wallet payment option, in the app
/// language.
String walletBalanceSubtitle() => 'core_account_wallet_balance'.trParams({
  'amount': walletBalanceAmount(),
});

/// Reloads the wallet balance (GET wallet) into the value Home and every
/// checkout show, so money credited since Home loaded (a top-up, a refund)
/// appears without a restart (BUG-096). True when the balance changed.
Future<bool> refreshWalletBalance() async {
  if (!Get.isRegistered<WalletRepository>() ||
      !Get.isRegistered<HomeController>()) {
    return false;
  }
  try {
    final data = await Get.find<WalletRepository>().fetch(
      language: apiLanguageCode(),
      perPage: 1,
    );
    final balance = num.tryParse('${data['balance'] ?? ''}');
    if (balance == null) return false;
    final text = balance == balance.roundToDouble()
        ? '${balance.toInt()}'
        : balance.toStringAsFixed(2);
    final home = Get.find<HomeController>();
    if (home.walletBalance.value == text) return false;
    home.walletBalance.value = text;
    return true;
  } catch (_) {
    // Keep the last known balance; the server still checks it at Pay.
    return false;
  }
}
