import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../widgets/auto_slide_network_images.dart';

import '../../../utils/app_fonts.dart';
class PharmacyProductCard extends StatelessWidget {
  final Map<String, dynamic> food;
  final bool isNotAccepting;
  final VoidCallback onTap;
  final VoidCallback onAdd;

  const PharmacyProductCard({
    super.key,
    required this.food,
    required this.isNotAccepting,
    required this.onTap,
    required this.onAdd,
  });

  bool get _needsPrescription => food['prescriptionRequired'] == true;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: _needsPrescription ? Clip.none : Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                      child: ColoredBox(
                        color: Colors.white,
                        // Whole product photo, not cropped to the tile.
                        child: AutoSlideNetworkImages(
                          images: foodGalleryImages(food),
                          fit: BoxFit.contain,
                          blurSigma: _needsPrescription ? 4 : 0,
                          showDots: !_needsPrescription,
                        ),
                      ),
                    ),
                  ),
                  if (_needsPrescription)
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: -13,
                      child: Container(
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF008282),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'pw_prescription_required'.tr,
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                  if ((food['discount']?.toString() ?? '').isNotEmpty)
                    PositionedDirectional(
                      top: 0,
                      start: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF5216),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(18),
                            bottomRight: Radius.circular(10),
                          ),
                        ),
                        child: Text(
                          food['discount'].toString(),
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 6,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  10,
                  _needsPrescription ? 18 : 8,
                  10,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food['title']!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      food['tag']!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFFA59A94),
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFFFAE00),
                          size: 12,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            '${food['rating']!} (${food['reviews']})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.outfit(
                              color: const Color(0xFF6B5E56),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                food['originalPrice']!,
                                style: AppFonts.outfit(
                                  color: const Color(0xFFA59A94),
                                  fontSize: 10,
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: const Color(0xFFA59A94),
                                ),
                              ),
                              Text(
                                food['price']!,
                                style: AppFonts.outfit(
                                  color: const Color(0xFFFF5216),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: isNotAccepting
                              ? () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'pw_pharmacy_closed_msg'.tr,
                                        style: AppFonts.outfit(),
                                      ),
                                      backgroundColor: const Color(0xFFEF4444),
                                    ),
                                  );
                                }
                              : onAdd,
                          child: Container(
                            height: 30,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              gradient: isNotAccepting
                                  ? null
                                  : const LinearGradient(
                                      colors: [
                                        Color(0xFFFF5216),
                                        Color(0xFFFFAE00),
                                      ],
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                              color: isNotAccepting
                                  ? const Color(0xFFA59A94)
                                  : null,
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: isNotAccepting
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: const Color(
                                          0xFFFF5216,
                                        ).withValues(alpha: 0.30),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.shopping_cart_outlined,
                                  color: Colors.white,
                                  size: 12,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  isNotAccepting
                                      ? 'pw_closed_caps'.tr
                                      : 'pw_add_caps'.tr,
                                  style: AppFonts.outfit(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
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
