import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../utils/app_fonts.dart';
import '../../utils/tier_benefits.dart';
import '../../widgets/keyboard_aware_sheet.dart';
import '../category_screen.dart';
import '../pay_later_screen.dart';

/// The benefits of the customer's tier, two to a row. Offers and Pay After
/// Delivery open their page and Free Delivery says how it works. Priority and
/// Admin's own benefits have no page: they stay plain labels.
class TierBenefitsRow extends StatelessWidget {
  const TierBenefitsRow({super.key, required this.benefits});

  final List<String> benefits;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < benefits.length; i += 2) ...[
          if (i > 0) const SizedBox(height: _gap),
          Row(
            children: [
              Expanded(child: _BenefitChip(label: benefits[i])),
              if (i + 1 < benefits.length) ...[
                const SizedBox(width: _gap),
                Expanded(child: _BenefitChip(label: benefits[i + 1])),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _BenefitChip extends StatelessWidget {
  const _BenefitChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final benefit = tierBenefitOf(label);
    final asset = switch (benefit) {
      TierBenefit.freeDelivery => 'lib/assets/images/delivery_icon.png',
      TierBenefit.priority => 'lib/assets/images/priority_icon.png',
      _ => null,
    };
    final text = switch (benefit) {
      TierBenefit.offers => 'core_rewards_benefit_offers'.tr,
      TierBenefit.freeDelivery => 'core_rewards_benefit_free_delivery'.tr,
      TierBenefit.payAfterDelivery => 'core_rewards_benefit_pay_after'.tr,
      TierBenefit.priority => 'core_rewards_benefit_priority'.tr,
      null => label,
    };
    final VoidCallback? onTap = switch (benefit) {
      TierBenefit.offers => () => Get.to(
        () => const CategoryScreen(categoryName: 'Food', offersOnly: true),
      ),
      TierBenefit.payAfterDelivery => () => Get.to(
        () => const PayLaterScreen(),
      ),
      TierBenefit.freeDelivery => () => _showFreeDelivery(context),
      TierBenefit.priority || null => null,
    };
    final radius = BorderRadius.circular(40);
    return Semantics(
      button: onTap != null,
      child: Material(
        color: Colors.grey.shade800,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (asset != null)
                  Image.asset(asset, width: 24, height: 24, fit: BoxFit.contain)
                else
                  Icon(
                    benefit == TierBenefit.payAfterDelivery
                        ? Icons.receipt_long_rounded
                        : Icons.percent_rounded,
                    color: const Color(0xFFFF5216),
                    size: 24,
                  ),
                const SizedBox(height: 2),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showFreeDelivery(BuildContext context) {
  showKeyboardAwareSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        24 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFFAF6F0),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'core_rewards_benefit_free_delivery'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2C2520),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'core_rewards_free_delivery_info'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF6B625B),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}
