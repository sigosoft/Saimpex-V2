import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../utils/app_fonts.dart';

class RedeemDetailSheet extends StatelessWidget {
  final Map<String, dynamic> reward;

  /// Called after the sheet closes when a redeemable reward's Redeem is
  /// tapped.
  final VoidCallback? onRedeem;

  const RedeemDetailSheet({super.key, required this.reward, this.onRedeem});

  static const double _closeSize = 44;

  static Future<void> show(
    BuildContext context,
    Map<String, dynamic> reward, {
    VoidCallback? onRedeem,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      clipBehavior: Clip.none,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (context) =>
          RedeemDetailSheet(reward: reward, onRedeem: onRedeem),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Only the reward's own data (rewardList): no sample store, title or
    // points when a field is missing.
    final store = (reward['store'] ?? '').toString();
    final title = (reward['title'] ?? '').toString();
    final subtitle = (reward['subtitle'] ?? '').toString();
    final points = (reward['points'] ?? '').toString();
    final progress = ((reward['progress'] as num?)?.toDouble() ?? 0).clamp(
      0.0,
      1.0,
    );
    final redeemable = reward['redeemable'] == true;
    final imageUrl = (reward['image'] ?? '').toString();

    final insides =
        (reward['insides'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];

    final bottomPad = MediaQuery.of(context).padding.bottom;
    final screenH = MediaQuery.sizeOf(context).height;
    // Same Stack pattern as food detail: close floats above sheet with a gap.
    const closeGap = 12.0;
    final sheetHeight = screenH * 0.85;

    return SizedBox(
      height: sheetHeight + _closeSize + closeGap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          // Sheet sits fully below the close button (gap above container)
          Positioned(
            top: _closeSize + closeGap,
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            height: 200,
                            width: double.infinity,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Image.network(
                                  imageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    color: const Color(0xFFF0EAE3),
                                    child: const Icon(
                                      Icons.card_giftcard_rounded,
                                      size: 40,
                                      color: Color(0xFFA59A94),
                                    ),
                                  ),
                                ),
                                // A dark pill keeps the white store name
                                // readable over a light photo or the
                                // placeholder (it was invisible there).
                                if (store.isNotEmpty)
                                  PositionedDirectional(
                                    top: 16,
                                    start: 16,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.45,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            store,
                                            style: AppFonts.outfit(
                                              color: Colors.white,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFF1A1A1A),
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  subtitle,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFF8A8A8A),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w400,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                if ('${reward['rewardValue'] ?? ''}'.isNotEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      14,
                                      16,
                                      16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFAF6F0),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                'core_redeem_reward_value'.tr,
                                                style: AppFonts.outfit(
                                                  color: const Color(
                                                    0xFFA59A94,
                                                  ),
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                            ),
                                            Image.asset(
                                              'lib/assets/images/currency.png',
                                              width: 22,
                                              height: 22,
                                              fit: BoxFit.contain,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          '${reward['rewardValue'] ?? ''}',
                                          style: AppFonts.outfit(
                                            color: const Color(0xFFFF5216),
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        // No description from the server: show
                                        // nothing rather than placeholder text.
                                        if ('${reward['rewardDescription'] ?? ''}'
                                            .trim()
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            '${reward['rewardDescription']}',
                                            style: AppFonts.outfit(
                                              color: const Color(0xFF6B635C),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w400,
                                              height: 1.45,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                if (insides.isNotEmpty)
                                  const SizedBox(height: 20),
                                if (insides.isNotEmpty)
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.shopping_basket_outlined,
                                        color: Color(0xFFFF5216),
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'core_redeem_whats_inside'.tr,
                                        style: AppFonts.outfit(
                                          color: const Color(0xFF1A1A1A),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                if (insides.isNotEmpty)
                                  const SizedBox(height: 12),
                                ...insides.map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFAF6F0),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 24,
                                            height: 24,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFFFF5216),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.check_rounded,
                                              color: Colors.white,
                                              size: 14,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Text(
                                              item,
                                              style: AppFonts.outfit(
                                                color: const Color(0xFF2C2520),
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  points,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFFFF5216),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    return Stack(
                                      children: [
                                        Container(
                                          height: 8,
                                          width: constraints.maxWidth,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEDE6DF),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          height: 8,
                                          width:
                                              constraints.maxWidth * progress,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFFFF5216),
                                                Color(0xFFFFAE00),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 18),
                                GestureDetector(
                                  onTap: redeemable && onRedeem != null
                                      ? () {
                                          Navigator.of(context).pop();
                                          onRedeem!();
                                        }
                                      : null,
                                  child: Container(
                                    width: double.infinity,
                                    height: 52,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: redeemable
                                          ? null
                                          : const Color(0xFFB0B0B0),
                                      gradient: redeemable
                                          ? const LinearGradient(
                                              colors: [
                                                Color(0xFFFF5216),
                                                Color(0xFFFFAE00),
                                              ],
                                            )
                                          : null,
                                      borderRadius: BorderRadius.circular(28),
                                    ),
                                    child: Text(
                                      'core_redeem_redeem'.tr,
                                      style: AppFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: bottomPad + 20),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Close — centered above sheet top edge with gap (matches food detail)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: _closeSize,
                  height: _closeSize,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.close,
                    color: Color(0xFFFF5216),
                    size: 22,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
