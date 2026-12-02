import 'package:flutter/material.dart';

import '../../utils/app_fonts.dart';

/// ★ rating, then the offer beside it. Sits at the top-start of every store
/// card (Home, Food, Under 30 See All, Favourites) so they all look the same.
/// No offer → only the rating.
class RatingOfferBadges extends StatelessWidget {
  final String rating;
  final String discount;

  const RatingOfferBadges({
    super.key,
    required this.rating,
    required this.discount,
  });

  /// From a store card map (`rating`, `discount`).
  factory RatingOfferBadges.of(Map item) => RatingOfferBadges(
    rating: (item['rating'] ?? '').toString().trim(),
    discount: (item['discount'] ?? '').toString().trim(),
  );

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.star_rounded,
                color: Color(0xFFFFAE00),
                size: 10,
              ),
              const SizedBox(width: 2),
              Text(
                rating,
                style: AppFonts.outfit(
                  color: Colors.black,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        if (discount.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE03A3A),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              discount,
              style: AppFonts.outfit(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
