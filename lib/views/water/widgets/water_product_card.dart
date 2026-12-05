import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../widgets/auto_slide_network_images.dart';

import '../../../utils/app_fonts.dart';

class WaterProductCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final bool isNotAccepting;
  final VoidCallback? onTap;

  /// Null hides Subscribe: the supplier has no plan for this product (W-05).
  final VoidCallback? onSubscribe;
  final VoidCallback onAdd;

  /// The add request for this product is running: ADD shows a spinner.
  final bool adding;

  const WaterProductCard({
    super.key,
    required this.product,
    required this.isNotAccepting,
    this.onTap,
    this.onSubscribe,
    required this.onAdd,
    this.adding = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 11,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFD4EEF8), Color(0xFFEAF6FB)],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 24, 8, 28),
                        child: AutoSlideNetworkImages(
                          images: foodGalleryImages(product),
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  if ('${product['discount'] ?? ''}'.trim().isNotEmpty)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF5216),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${product['discount']}',
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    start: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5216).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        (product['quantity'] ?? '1 BOTTLE').toString(),
                        style: AppFonts.outfit(
                          color: const Color(0xFFFF5216),
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5216).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        (product['size'] ?? '19L').toString(),
                        style: AppFonts.outfit(
                          color: const Color(0xFFFF5216),
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 13,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (product['title'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFFFAE00),
                          size: 11,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            '${product['rating']} (${product['reviews']})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.outfit(
                              color: const Color(0xFF7A6A60),
                              fontSize: 9,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          (product['price'] ?? '').toString(),
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          (product['originalPrice'] ?? '').toString(),
                          style: AppFonts.outfit(
                            color: const Color(0xFFA59A94),
                            fontSize: 9,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: const Color(0xFFA59A94),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        if (onSubscribe != null) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: isNotAccepting ? null : onSubscribe,
                              child: Container(
                                height: 30,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isNotAccepting
                                        ? const Color(0xFFD9D1C9)
                                        : const Color(0xFFFF5216),
                                    width: 1.2,
                                  ),
                                ),
                                child: Text(
                                  'pw_subscribe_caps'.tr,
                                  style: AppFonts.outfit(
                                    color: isNotAccepting
                                        ? const Color(0xFFA59A94)
                                        : const Color(0xFFFF5216),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: GestureDetector(
                            onTap: isNotAccepting ? null : onAdd,
                            child: Container(
                              height: 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: isNotAccepting
                                    ? null
                                    : const LinearGradient(
                                        colors: [
                                          Color(0xFFFF5216),
                                          Color(0xFFFFAE00),
                                        ],
                                      ),
                                color: isNotAccepting
                                    ? const Color(0xFFA59A94)
                                    : null,
                                boxShadow: isNotAccepting
                                    ? null
                                    : [
                                        BoxShadow(
                                          color: const Color(
                                            0xFFFF5216,
                                          ).withValues(alpha: 0.2),
                                          blurRadius: 6,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                              ),
                              child: adding
                                  ? const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.6,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.shopping_cart_outlined,
                                          color: Colors.white,
                                          size: 11,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          isNotAccepting
                                              ? 'pw_closed_caps'.tr
                                              : 'pw_add_caps'.tr,
                                          style: AppFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
