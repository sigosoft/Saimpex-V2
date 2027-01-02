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
        // Not rated yet: no star with nothing beside it.
        if (rating.isNotEmpty)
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
          if (rating.isNotEmpty) const SizedBox(width: 8),
          Flexible(
            child: StoreOfferBadge(
              discount,
              color: const Color(0xFFE03A3A),
              radius: 6,
            ),
          ),
        ],
      ],
    );
  }
}

/// The pill with a store's offer ("Up to 14% OFF"). Always one line: where
/// there is too little room it gets smaller instead of overflowing. Put it in
/// a [Flexible] inside a row.
class StoreOfferBadge extends StatelessWidget {
  final String text;
  final Color color;
  final double radius;
  final double fontSize;
  final FontWeight fontWeight;
  final EdgeInsets padding;

  const StoreOfferBadge(
    this.text, {
    super.key,
    this.color = const Color(0xFFFF5216),
    this.radius = 8,
    this.fontSize = 9,
    this.fontWeight = FontWeight.bold,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Text(
          text,
          maxLines: 1,
          style: AppFonts.outfit(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: fontWeight,
          ),
        ),
      ),
    );
  }
}
