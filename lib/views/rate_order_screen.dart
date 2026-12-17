import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/network/api_constants.dart';
import '../core/network/api_exception.dart';
import '../models/order_repository.dart';
import '../models/service_booking_detail.dart' show cleanerPhotoUrl;
import '../utils/rated_orders.dart';
import '../utils/api_language.dart';
import '../utils/toast_helper.dart';
import '../widgets/app_back_button.dart';
import 'rating_reviews_screen.dart';

import '../utils/app_fonts.dart';

class RateOrderScreen extends StatefulWidget {
  final ReviewTarget? reviewTarget;

  /// Numeric order id sent to customer/submitRating.
  final int? orderId;

  /// A service booking: the first card rates the provider, not a restaurant.
  final bool isService;

  /// Service bookings without a delivery driver (car wash, home cleaning,
  /// gas at home) hide the delivery card.
  final bool hasDelivery;

  /// A grocery or local-store order: "Rate the store", without the food tags
  /// (tasty food, portion).
  final bool isStore;

  /// Home cleaning: the booking's assigned cleaner, rated separately.
  final Map<String, dynamic>? cleaner;

  /// The provider's name from the booking card, shown until (or when)
  /// the rating call doesn't name the vendor (BUG-097).
  final String providerName;

  const RateOrderScreen({
    super.key,
    this.reviewTarget,
    this.orderId,
    this.isService = false,
    this.hasDelivery = true,
    this.isStore = false,
    this.cleaner,
    this.providerName = '',
  });

  @override
  State<RateOrderScreen> createState() => _RateOrderScreenState();
}

class _RateOrderScreenState extends State<RateOrderScreen> {
  int restaurantRating = 0;
  int deliveryRating = 0;
  int cleanerRating = 0;

  /// Who is being rated, from GET customer/rating; the form only said
  /// "Rate the restaurant" / "your delivery" (CA-22).
  String _vendorName = '';
  String _vendorImage = '';
  String _driverName = '';
  String _driverImage = '';

  /// The order's items from GET customer/rating (food and grocery only: the
  /// API takes item ratings for product types 1 and 2).
  List<Map<String, dynamic>> _items = const [];

  /// Stars chosen per item, keyed `type_productId`.
  final Map<String, int> _itemRatings = {};

  @override
  void initState() {
    super.initState();
    _loadNames();
  }

  Future<void> _loadNames() async {
    final orderId = widget.orderId;
    if (orderId == null || !Get.isRegistered<OrderRepository>()) return;
    try {
      final data = await Get.find<OrderRepository>().rating(
        orderId: orderId,
        language: apiLanguageCode(),
      );
      if (!mounted) return;
      String text(Object? value) {
        final result = '${value ?? ''}'.trim();
        return result == 'null' ? '' : result;
      }

      final vendor = data['vendor'] is Map ? data['vendor'] as Map : const {};
      final driver = data['driver'] is Map ? data['driver'] as Map : const {};
      final localName = text(vendor['name_${apiLanguageCode()}']);
      final items = <Map<String, dynamic>>[];
      final rawItems = data['items'];
      if (rawItems is List && !widget.isService) {
        for (final raw in rawItems) {
          if (raw is! Map) continue;
          final type = int.tryParse('${raw['product_type']}') ?? 0;
          final id = int.tryParse('${raw['product_id']}') ?? 0;
          if ((type != 1 && type != 2) || id < 1) continue;
          final name = text(raw['name_${apiLanguageCode()}']);
          items.add({
            'key': '${type}_$id',
            'productId': id,
            'productType': type,
            'name': name.isNotEmpty ? name : text(raw['name_en']),
            'image': ApiConstants.mediaUrl(text(raw['image'])) ?? '',
            'quantity': int.tryParse('${raw['quantity']}') ?? 1,
            // Already rated before: shown, not sent again.
            'rated': int.tryParse('${raw['rating']}') ?? 0,
          });
        }
      }
      setState(() {
        _items = items;
        _vendorName = localName.isNotEmpty ? localName : text(vendor['name']);
        _vendorImage = ApiConstants.mediaUrl(text(vendor['image'])) ?? '';
        _driverName = text(driver['name']);
        _driverImage = ApiConstants.mediaUrl(text(driver['image'])) ?? '';
      });
    } on ApiException {
      // The generic titles stay.
    }
  }

  final Set<String> selectedRestaurantTags = {};
  final Set<String> selectedDeliveryTags = {};
  final Set<String> selectedCleanerTags = {};

  final List<String> cleanerTags = [
    'svc_tag_on_time',
    'svc_tag_thorough',
    'svc_tag_friendly',
  ];

  // Translation keys; the comment sent to the server uses the shown text.
  final List<String> restaurantTags = [
    'orders_tag_tasty_food',
    'orders_tag_clean_packaging',
    'orders_tag_good_portion',
  ];
  final List<String> deliveryTags = [
    'orders_tag_fast_delivery',
    'orders_tag_polite',
    'orders_tag_safe_handling',
  ];

  final TextEditingController _reviewController = TextEditingController();
  bool _submitting = false;

  /// Submit was tapped without a provider/store rating: say so on the form.
  bool _showRateHint = false;

  Future<void> _submit() async {
    if (_submitting) return;
    final orderId = widget.orderId;
    if (orderId == null ||
        orderId < 1 ||
        !Get.isRegistered<OrderRepository>()) {
      showAppToast(
        'orders_cannot_rate'.tr,
        backgroundColor: const Color(0xFFEF4444),
      );
      return;
    }
    if (restaurantRating < 1) {
      setState(() => _showRateHint = true);
      showAppToast(
        'orders_rate_store_first'.tr,
        backgroundColor: const Color(0xFFEF4444),
      );
      return;
    }
    String comment(Set<String> tags, String text) =>
        [...tags.map((tag) => tag.tr), if (text.isNotEmpty) text].join(', ');
    // Store and driver tags go in their own fields, in English so they can be
    // counted (CA-23 / C-B17: they were saved inside the comment).
    List<String> tagValues(Set<String> tags) => [
      for (final tag in tags) Get.translations['en']?[tag] ?? tag,
    ];
    setState(() => _submitting = true);
    try {
      final message = await Get.find<OrderRepository>().submitRating(
        orderId: orderId,
        vendorRating: restaurantRating,
        driverRating: deliveryRating,
        vendorComment: _reviewController.text.trim(),
        vendorTags: tagValues(selectedRestaurantTags),
        driverTags: tagValues(selectedDeliveryTags),
        cleanerRating: widget.cleaner == null ? 0 : cleanerRating,
        cleanerComment: comment(selectedCleanerTags, ''),
        products: [
          for (final item in _items)
            if ((item['rated'] as int) == 0 &&
                (_itemRatings[item['key']] ?? 0) > 0)
              {
                'product_id': item['productId'],
                'product_type': item['productType'],
                'rating': _itemRatings[item['key']],
              },
        ],
        language: apiLanguageCode(),
      );
      // My Orders hides the Rate button for this order from now on.
      await RatedOrders.add(orderId);
      if (!mounted) return;
      // Without a store to show reviews for, the reviews screen only said
      // "Reviews are not available here" (C-B16): go back to the list.
      // Leave before the toast: with a snackbar open, Get.back() only
      // closes the snackbar and the form stayed on screen.
      final target = widget.reviewTarget;
      if (target == null) {
        Navigator.of(context).pop(true);
      } else {
        Get.off(() => RatingReviewsScreen(target: target));
      }
      showAppToast(
        message.isEmpty ? 'orders_rating_submitted'.tr : message,
        backgroundColor: const Color(0xFF00B25C),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF6F0),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          color: const Color(0xFFFAF6F0),
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 10,
            left: 16,
            right: 16,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppBackButton(onTap: () => Navigator.pop(context)),
              ),
              Text(
                'orders_rate_your_order'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildExperienceCard(
                    imageUrl: _vendorImage,
                    // A service booking isn't food (BUG-097).
                    fallbackAsset: widget.isService
                        ? 'lib/assets/images/Home_cleaning.png'
                        : 'lib/assets/images/Food.png',
                    title: widget.isService
                        ? 'svc_rate_provider'.tr
                        : widget.isStore
                        ? 'orders_rate_store'.tr
                        : 'orders_rate_restaurant'.tr,
                    name: _vendorName.isNotEmpty
                        ? _vendorName
                        : widget.providerName,
                    rating: restaurantRating,
                    onRatingChanged: (value) {
                      setState(() {
                        restaurantRating = value;
                        _showRateHint = false;
                      });
                    },
                    // Food tags (tasty, portion) don't fit a service.
                    tags: widget.isService || widget.isStore
                        ? const []
                        : restaurantTags,
                    selectedTags: selectedRestaurantTags,
                  ),
                  if (_showRateHint)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 6,
                        top: 8,
                      ),
                      child: Text(
                        'orders_rate_store_first'.tr,
                        style: AppFonts.outfit(
                          color: const Color(0xFFEF4444),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (widget.cleaner != null) ...[
                    const SizedBox(height: 14),
                    _buildExperienceCard(
                      imageUrl: cleanerPhotoUrl(widget.cleaner!),
                      title: 'svc_rate_cleaner'.trParams({
                        'name': '${widget.cleaner!['name'] ?? ''}'.trim(),
                      }),
                      rating: cleanerRating,
                      onRatingChanged: (value) {
                        setState(() => cleanerRating = value);
                      },
                      tags: cleanerTags,
                      selectedTags: selectedCleanerTags,
                    ),
                  ],
                  if (widget.hasDelivery) ...[
                    const SizedBox(height: 14),
                    _buildExperienceCard(
                      imageUrl: _driverImage,
                      fallbackAsset: 'lib/assets/images/delivery_icon.png',
                      title: 'orders_rate_delivery'.tr,
                      name: _driverName,
                      rating: deliveryRating,
                      onRatingChanged: (value) {
                        setState(() => deliveryRating = value);
                      },
                      tags: deliveryTags,
                      selectedTags: selectedDeliveryTags,
                    ),
                  ],
                  if (_items.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(
                      'orders_rate_items'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final item in _items) _buildItemRow(item),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'orders_detailed_review'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: TextField(
                      controller: _reviewController,
                      maxLines: 5,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: 'orders_review_hint'.tr,
                        hintStyle: AppFonts.outfit(
                          color: const Color(0xFFC4B8B0),
                          fontSize: 13,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              MediaQuery.of(context).viewPadding.bottom + 12,
            ),
            child: GestureDetector(
              onTap: _submit,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF5216).withValues(alpha: 0.32),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  'orders_submit_rating'.tr,
                  style: AppFonts.outfit(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExperienceCard({
    required String imageUrl,
    String? fallbackAsset,
    required String title,
    String name = '',
    required int rating,
    required ValueChanged<int> onRatingChanged,
    required List<String> tags,
    required Set<String> selectedTags,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  imageUrl,
                  width: 62,
                  height: 62,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    if (fallbackAsset != null) {
                      return Image.asset(
                        fallbackAsset,
                        width: 62,
                        height: 62,
                        fit: BoxFit.cover,
                      );
                    }
                    return Container(
                      width: 62,
                      height: 62,
                      color: const Color(0xFFEAD8C9),
                      child: const Icon(
                        Icons.image_outlined,
                        color: Colors.white,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (name.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.outfit(
                          color: const Color(0xFF7A6A60),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    _buildStarSelector(
                      rating: rating,
                      onRatingChanged: onRatingChanged,
                      size: 26,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags.map((tag) {
              final isSelected = selectedTags.contains(tag);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (isSelected) {
                      selectedTags.remove(tag);
                    } else {
                      selectedTags.add(tag);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFFE8D9)
                        : const Color(0xFFF6EEE8),
                    borderRadius: BorderRadius.circular(20),
                    border: isSelected
                        ? Border.all(color: const Color(0xFFFF5216), width: 0.8)
                        : null,
                  ),
                  child: Text(
                    tag.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildItemRow(Map<String, dynamic> item) {
    final locked = (item['rated'] as int) > 0;
    final rating = locked
        ? item['rated'] as int
        : (_itemRatings[item['key']] ?? 0);
    final image = '${item['image']}';
    Widget placeholder() => Container(
      width: 54,
      height: 54,
      color: const Color(0xFFEAD8C9),
      child: const Icon(Icons.image_outlined, color: Colors.white),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: image.isEmpty
                ? placeholder()
                : Image.network(
                    image,
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => placeholder(),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item['name']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'x${item['quantity']}',
                  style: AppFonts.outfit(
                    color: const Color(0xFF7A6A60),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                IgnorePointer(
                  ignoring: locked,
                  child: _buildStarSelector(
                    rating: rating,
                    size: 22,
                    onRatingChanged: (value) =>
                        setState(() => _itemRatings['${item['key']}'] = value),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStarSelector({
    required int rating,
    required ValueChanged<int> onRatingChanged,
    double size = 22,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final starIndex = index + 1;
        final isFilled = starIndex <= rating;
        return GestureDetector(
          onTap: () => onRatingChanged(starIndex),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Icon(
              isFilled ? Icons.star_rounded : Icons.star_border_rounded,
              color: isFilled
                  ? const Color(0xFFFFAE00)
                  : const Color(0xFFC8BEB8),
              size: size,
            ),
          ),
        );
      }),
    );
  }
}
