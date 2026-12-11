import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/network/api_exception.dart';
import '../../../models/pharmacy_repository.dart';
import '../../../utils/api_language.dart';
import '../../../utils/toast_helper.dart';
import '../../widgets/auto_slide_network_images.dart';

import '../../../utils/app_fonts.dart';
void showPharmacyProductDetailsSheet(
  BuildContext context, {
  required Map<String, dynamic> food,
  required bool isNotAccepting,
  required Future<bool> Function() onAdd,
  int? menuId,
  int? pharmacyId,
  void Function(Map<String, dynamic> generic)? onOpenGeneric,
}) {
  var requested = false;
  var isLiked = false;
  var adding = false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          if (!requested &&
              menuId != null &&
              pharmacyId != null &&
              Get.isRegistered<PharmacyRepository>()) {
            requested = true;
            final sheetContext = context;
            Future<void>(() async {
              try {
                final detail = await Get.find<PharmacyRepository>()
                    .fetchItemDetail(
                      menuId: menuId,
                      pharmacyId: pharmacyId,
                      language: apiLanguageCode(),
                    );
                if (!sheetContext.mounted) return;
                food.addAll(detail);
                setModalState(() {});
              } on ApiException catch (error) {
                if (!sheetContext.mounted) return;
                showAppToast(error.message);
              }
            });
          }
          final description =
              (food['description'] as String?)?.trim().isNotEmpty == true
              ? food['description'].toString()
              : 'pw_product_default_description'.tr;
          final discount = food['discount']?.toString() ?? '';
          final needsPrescription = food['prescriptionRequired'] == true;
          final genericName = food['genericName']?.toString() ?? '';
          final generic = food['genericEquivalent'] is Map
              ? Map<String, dynamic>.from(food['genericEquivalent'] as Map)
              : null;
          final bottomSafe = MediaQuery.viewPaddingOf(context).bottom;
          return Padding(
            padding: EdgeInsets.only(bottom: bottomSafe),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.62,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF8F3),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(28),
                                ),
                                child: AspectRatio(
                                  aspectRatio: 16 / 10,
                                  child: ColoredBox(
                                    color: Colors.white,
                                    // Whole product photo, not cropped.
                                    child: AutoSlideNetworkImages(
                                      images: foodGalleryImages(food),
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  16,
                                  20,
                                  12,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      food['title']!,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF2C2520),
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      food['tag']!,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFFA59A94),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    if (needsPrescription) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF008282),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          'pw_prescription_required'.tr,
                                          style: AppFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        Text(
                                          food['price']!,
                                          style: AppFonts.outfit(
                                            color: const Color(0xFFFF5216),
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          food['originalPrice']!,
                                          style: AppFonts.outfit(
                                            color: const Color(0xFFA59A94),
                                            fontSize: 13,
                                            decoration:
                                                TextDecoration.lineThrough,
                                            decorationColor: const Color(
                                              0xFFA59A94,
                                            ),
                                          ),
                                        ),
                                        if (discount.isNotEmpty) ...[
                                          const SizedBox(width: 10),
                                          Text(
                                            discount,
                                            style: AppFonts.outfit(
                                              color: const Color(0xFFFF5216),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          color: Color(0xFFFFAE00),
                                          size: 16,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${food['rating']!} (${food['reviews']!})',
                                          style: AppFonts.outfit(
                                            color: const Color(0xFF2C2520),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      description,
                                      textAlign: TextAlign.justify,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF7A6A60),
                                        fontSize: 12,
                                        height: 1.55,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    if (genericName.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Text(
                                        'pw_generic_name'.trParams({
                                          'name': genericName,
                                        }),
                                        style: AppFonts.outfit(
                                          color: const Color(0xFF2C2520),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    if (generic != null &&
                                        onOpenGeneric != null) ...[
                                      const SizedBox(height: 8),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          onOpenGeneric(generic);
                                        },
                                        child: Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFE6F4F4),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.medication_outlined,
                                                color: Color(0xFF008282),
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  'pw_see_generic'.trParams({
                                                    'name':
                                                        '${generic['title'] ?? ''}',
                                                  }),
                                                  style: AppFonts.outfit(
                                                    color: const Color(
                                                      0xFF008282,
                                                    ),
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              const Icon(
                                                Icons.chevron_right_rounded,
                                                color: Color(0xFF008282),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: isNotAccepting
                                    ? () {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'pw_pharmacy_closed_msg'.tr,
                                              style: AppFonts.outfit(),
                                            ),
                                            backgroundColor: const Color(
                                              0xFFEF4444,
                                            ),
                                          ),
                                        );
                                      }
                                    : () async {
                                        if (adding) return;
                                        adding = true;
                                        var added = false;
                                        try {
                                          added = await onAdd();
                                        } finally {
                                          adding = false;
                                        }
                                        if (!context.mounted || !added) {
                                          return;
                                        }
                                        Navigator.pop(context);
                                      },
                                child: Container(
                                  height: 48,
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
                                    borderRadius: BorderRadius.circular(24),
                                    boxShadow: isNotAccepting
                                        ? null
                                        : [
                                            BoxShadow(
                                              color: const Color(
                                                0xFFFF5216,
                                              ).withValues(alpha: 0.28),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.shopping_cart_outlined,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        isNotAccepting
                                            ? 'pw_closed_caps'.tr
                                            : 'pw_add_caps'.tr,
                                        style: AppFonts.outfit(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            GestureDetector(
                              onTap: () {
                                setModalState(() {
                                  isLiked = !isLiked;
                                });
                              },
                              child: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFFEAD8C9),
                                    width: 0.8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.04,
                                      ),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  isLiked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: isLiked
                                      ? const Color(0xFFFF5216)
                                      : const Color(0xFFA59A94),
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: -52,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.close_rounded,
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
        },
      );
    },
  );
}
