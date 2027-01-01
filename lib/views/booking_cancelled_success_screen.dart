import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/home_controller.dart';
import '../widgets/app_back_button.dart';
import '../navigation/bottom_nav_router.dart';

import '../utils/app_fonts.dart';
import '../utils/currency.dart';

/// Shown after a user confirms cancelling a booking (e.g. car wash).
class BookingCancelledSuccessScreen extends StatelessWidget {
  final String? bookingId;

  /// What went back to the wallet: 0 for a cash booking (nothing was paid, so
  /// no refund is mentioned), null when the server does not say.
  final num? refunded;

  const BookingCancelledSuccessScreen({
    super.key,
    this.bookingId,
    this.refunded,
  });

  String get _message {
    final amount = refunded;
    return [
      'core_cancelled_message'.tr,
      if (amount == null)
        'core_cancelled_refund_rule'.tr
      else if (amount > 0)
        'core_cancelled_refunded'.trParams({'amount': mruMoney(amount)}),
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFAF8F2),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFAF8F2),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF8F2),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomPad),
            child: Column(
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppBackButton(onTap: () => _goHome(context)),
                ),
                const Spacer(flex: 2),
                Image.asset(
                  'lib/assets/images/Success.png',
                  width: 100,
                  height: 100,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF5216),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 52,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'core_cancelled_title'.tr,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1A1A1A),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _message,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: const Color(0xFF6E6E6E),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
                const Spacer(flex: 3),
                GestureDetector(
                  onTap: () => _goHome(context),
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: const Color(0xFFE8E4E0),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      'core_cancelled_back_home'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFFFF5216),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _goHome(BuildContext context) {
    if (Get.isRegistered<HomeController>()) {
      BottomNavRouter.returnToShell(tabIndex: HomeController.navHome);
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
