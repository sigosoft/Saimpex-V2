import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../controllers/home_controller.dart';
import '../../core/network/api_exception.dart';
import '../../models/cart_repository.dart';
import '../../models/water_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/store_labels.dart';
import '../../utils/toast_helper.dart';
import '../chat_screen.dart';
import '../cart_screen.dart';
import '../../widgets/bottom_chat_icon.dart';
import 'widgets/water_product_details_sheet.dart';
import 'water_product_subscription_screen.dart';
import '../../widgets/app_back_button.dart';
import '../widgets/auto_slide_network_images.dart';

import '../../utils/app_fonts.dart';
import '../widgets/search_mic_button.dart';

class WaterSupplierDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> supplier;

  /// Text to search for when the screen opens: a product picked from the app
  /// search, so the store shows only that product (clearing it shows all).
  final String? initialSearch;

  const WaterSupplierDetailsScreen({
    super.key,
    required this.supplier,
    this.initialSearch,
  });

  @override
  State<WaterSupplierDetailsScreen> createState() =>
      _WaterSupplierDetailsScreenState();
}

class _WaterSupplierDetailsScreenState
    extends State<WaterSupplierDetailsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _searchAnchorKey = GlobalKey();
  bool _isFavorite = false;
  bool _showStickySearch = false;
  bool showCartBar = false;
  Map<String, dynamic>? lastAddedItem;

  int parsePrice(String priceStr) {
    final clean = priceStr.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(clean) ?? 0;
  }

  /// search bar height (48) + small padding
  static const double _stickyExtent = 56;

  List<Map<String, dynamic>> products = const [];

  void _onSearchChanged() {
    if (mounted) setState(() {});
  }

  /// The supplier's products whose name contains the search text.
  List<Map<String, dynamic>> get _visibleProducts {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return products;
    return products
        .where((p) => '${p['title'] ?? ''}'.toLowerCase().contains(query))
        .toList();
  }

  bool _productsLoading = true;

  /// Products with a subscription plan; Subscribe shows only on those.
  Set<int> _planProductIds = const {};

  /// Loads this supplier's products from the API (water/categories, then water/items).
  Future<void> _loadProducts() async {
    final vendorId = (widget.supplier['vendorId'] as int?) ?? 0;
    if (vendorId == 0 || !Get.isRegistered<WaterRepository>()) {
      setState(() => _productsLoading = false);
      return;
    }
    try {
      final repository = Get.find<WaterRepository>();
      final result = await repository.fetchSupplierProducts(
        waterVendorId: vendorId,
        language: apiLanguageCode(),
      );
      final planProducts = await repository.planProductIds(
        waterVendorId: vendorId,
        language: apiLanguageCode(),
      );
      if (!mounted) return;
      setState(() {
        products = result;
        _planProductIds = planProducts;
        _productsLoading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _productsLoading = false);
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _searchController.text = widget.initialSearch?.trim() ?? '';
    _searchController.addListener(_onSearchChanged);
    _loadProducts();
  }

  /// The cart bar shows the server cart's item count and total (it showed the
  /// last added item's price).
  Future<void> _refreshCartTotals() async {
    if (!Get.isRegistered<HomeController>() ||
        !Get.isRegistered<CartRepository>()) {
      return;
    }
    try {
      final totals = await Get.find<CartRepository>().fetchCartTotals(
        apiLanguageCode(),
      );
      final home = Get.find<HomeController>();
      home.cartItemCount.value = totals.count;
      home.cartAmount.value = totals.amount;
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!mounted) return;
    final ctx = _searchAnchorKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final topInset = MediaQuery.paddingOf(context).top;
    final shouldShow = top <= topInset + 2;
    if (shouldShow != _showStickySearch) {
      setState(() => _showStickySearch = shouldShow);
    }
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFEAD8C9), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: Color(0xFFA59A94),
              size: 22,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: AppFonts.outfit(color: Colors.black, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'pw_find_from_supplier'.tr,
                  hintStyle: AppFonts.outfit(
                    color: const Color(0xFFA59A94),
                    fontSize: 13,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SearchMicButton(
              controller: _searchController,
              size: 28,
              iconSize: 16,
              idleColor: const Color(0xFFFFF0E6),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : Get.put(HomeController());
    final supplierName =
        widget.supplier['name'] ?? widget.supplier['title'] ?? '';
    final subtitle =
        widget.supplier['subtitle'] ?? 'pw_premium_purified_water'.tr;
    final rating = _ratingText(widget.supplier['rating']);
    final time = (widget.supplier['time'] ?? '').toString();
    final dist = (widget.supplier['dist'] ?? '').toString();
    final discount = (widget.supplier['discount'] ?? '').toString();
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF6F0),
        body: Stack(
          children: [
            Obx(() {
              final hasItems =
                  controller.cartItemCount.value > 0 || showCartBar;
              return SingleChildScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(
                  bottom: hasItems ? bottomInset + 88 : 32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Stack with Banner Image and Overlapping Details Card
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Hero Banner Graphic
                        Container(
                          height: 180,
                          width: double.infinity,
                          color: const Color(0xFF007BFF),
                          child: Image.asset(
                            'lib/assets/images/water Details banner.png',
                            width: double.infinity,
                            height: 180,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF007BFF),
                                    Color(0xFF00C6FF),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Floating Supplier Details Card
                        Container(
                          margin: const EdgeInsets.only(
                            top: 130,
                            left: 16,
                            right: 16,
                          ),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Title & Green Rating Pill
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      supplierName,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF1A1A1A),
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  if (rating.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0A8A00),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.star_rounded,
                                            color: Colors.white,
                                            size: 13,
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            rating,
                                            style: AppFonts.outfit(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),

                              // Subtitle
                              Text(
                                subtitle,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF7A6A60),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 12),

                              // Info Tags Row
                              Row(
                                children: [
                                  if (time.isNotEmpty) ...[
                                    const Icon(
                                      Icons.access_time_rounded,
                                      color: Color(0xFFFF5216),
                                      size: 15,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      time,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF2C2520),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  if (dist.isNotEmpty) ...[
                                    if (time.isNotEmpty)
                                      const SizedBox(width: 14),
                                    const Icon(
                                      Icons.location_on_outlined,
                                      color: Color(0xFFFF5216),
                                      size: 15,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      dist,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF2C2520),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  if (discount.isNotEmpty) ...[
                                    if (time.isNotEmpty || dist.isNotEmpty)
                                      const SizedBox(width: 14),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF5216),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        discount,
                                        style: AppFonts.outfit(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Chat with Supplier & Favorite Buttons
                              Row(
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        Get.to(
                                          () => ChatScreen(
                                            restaurant: widget.supplier,
                                          ),
                                        );
                                      },
                                      child: Container(
                                        height: 46,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFFFF5216),
                                              Color(0xFFFFAE00),
                                            ],
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            23,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(
                                                0xFFFF5216,
                                              ).withValues(alpha: 0.3),
                                              blurRadius: 8,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const BottomChatIcon(
                                              size: 18,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'pw_chat_with_supplier'.tr,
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
                                      setState(() {
                                        _isFavorite = !_isFavorite;
                                      });
                                    },
                                    child: Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFAF6F0),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: const Color(0xFFEAD8C9),
                                          width: 1.0,
                                        ),
                                      ),
                                      child: Icon(
                                        _isFavorite
                                            ? Icons.favorite_rounded
                                            : Icons.favorite_border_rounded,
                                        color: _isFavorite
                                            ? const Color(0xFFFF5216)
                                            : const Color(0xFF2C2520),
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // Pins when scrolled: search
                    KeyedSubtree(
                      key: _searchAnchorKey,
                      child: _showStickySearch
                          ? const SizedBox(height: _stickyExtent)
                          : _buildSearchBar(),
                    ),

                    const SizedBox(height: 24),

                    // Products Title Heading
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'pw_products'.tr,
                        style: AppFonts.outfit(
                          color: const Color(0xFF1A1A1A),
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // 2-Column Products Grid
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _productsLoading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: Color(0xFFFF5216),
                              ),
                            )
                          : _visibleProducts.isEmpty
                          ? Center(
                              child: Text(
                                'pw_no_products_available'.tr,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF6B6B6B),
                                ),
                              ),
                            )
                          : GridView.builder(
                              shrinkWrap: true,
                              // Without this the grid adds the status-bar
                              // inset above the first row (big gap under
                              // the "Products" heading).
                              padding: EdgeInsets.zero,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _visibleProducts.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 14,
                                    mainAxisSpacing: 16,
                                    childAspectRatio: 0.64,
                                  ),
                              itemBuilder: (context, index) {
                                final item = _visibleProducts[index];
                                return _buildProductCard(item);
                              },
                            ),
                    ),
                  ],
                ),
              );
            }),

            // Sticky search overlay
            if (_showStickySearch)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Material(
                  elevation: 2,
                  color: const Color(0xFFFAF6F0),
                  child: Padding(
                    padding: EdgeInsets.only(top: topInset, bottom: 8),
                    child: _buildSearchBar(),
                  ),
                ),
              ),

            // Floating back button (hidden while sticky is pinned)
            if (!_showStickySearch)
              PositionedDirectional(
                top: topInset + 10,
                start: 16,
                child: AppBackButton(onTap: () => Get.back()),
              ),

            // Floating Cart Summary Bar Popup
            Positioned(
              bottom: bottomInset + 16,
              left: 16,
              right: 16,
              child: Obx(() {
                final hasItems =
                    controller.cartItemCount.value > 0 || showCartBar;
                if (!hasItems) return const SizedBox.shrink();
                return _buildCartBar();
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartBar() {
    final readyIn = widget.supplier['time']?.toString() ?? '';
    final lastItem =
        lastAddedItem ??
        (Get.isRegistered<HomeController>()
            ? Get.find<HomeController>().lastCartItem
            : null);
    final price = lastItem?['price']?.toString() ?? '';
    final cartAmount = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>().cartAmount.value
        : 0.0;
    final totalText = cartAmount > 0
        ? 'mru'.trParams({
            'amount': cartAmount == cartAmount.roundToDouble()
                ? cartAmount.toInt().toString()
                : cartAmount.toStringAsFixed(2),
          })
        : price;
    final title =
        lastItem?['title']?.toString() ??
        lastItem?['itemName']?.toString() ??
        '';
    final portion =
        lastItem?['bottleTag']?.toString() ??
        lastItem?['sizeTag']?.toString() ??
        lastItem?['itemPortion']?.toString() ??
        '';
    final image =
        lastItem?['image']?.toString() ?? lastItem?['itemImage']?.toString();

    return GestureDetector(
      onTap: () {
        Get.to(
          () => CartScreen(
            showBottomNav: false,
            storeName:
                widget.supplier['name'] ?? widget.supplier['title'] ?? '',
            itemName: title,
            itemPortion: portion,
            basePrice: parsePrice(price),
            itemImage: image,
          ),
        );
      },
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: Color(0xFFFF5216),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Obx(() {
                final count = Get.isRegistered<HomeController>()
                    ? Get.find<HomeController>().cartItemCount.value
                    : 1;
                final displayCount = count > 0 ? count : 1;
                return Text(
                  '$displayCount',
                  style: AppFonts.outfit(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                );
              }),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Obx(() {
                    final count = Get.isRegistered<HomeController>()
                        ? Get.find<HomeController>().cartItemCount.value
                        : 1;
                    final displayCount = count > 0 ? count : 1;
                    return Text(
                      'pw_view_cart_items'.trParams({
                        'items': itemsCountLabel(displayCount),
                      }),
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  }),
                  if (readyIn.isNotEmpty)
                    Text(
                      'pw_ready_in'.trParams({'time': readyIn}),
                      style: AppFonts.outfit(
                        color: const Color(0xFFA59A94),
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  totalText,
                  style: AppFonts.outfit(
                    color: const Color(0xFFFF5216),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFFF5216),
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// An add request is running: a second tap on ADD is ignored until it ends.
  bool _adding = false;

  bool get _supplierNotAccepting =>
      widget.supplier['isClosed'] == true ||
      widget.supplier['isTemporarilyClosed'] == true;

  /// The product whose ADD is running, for its spinner.
  int? _addingProductId;

  Widget _buildProductCard(Map<String, dynamic> item) {
    Future<void> handleAdd() async {
      if (_adding || !Get.isRegistered<WaterRepository>()) return;
      // A closed or busy supplier takes no new items (R2-BUG-050), like the
      // restaurant, grocery and pharmacy pages.
      if (_supplierNotAccepting) {
        showAppToast(
          'pw_temporarily_not_accepting_orders'.tr,
          backgroundColor: const Color(0xFFEF4444),
        );
        return;
      }
      final productId = int.tryParse('${item['productId']}') ?? 0;
      if (productId == 0) {
        // Sample items on this screen have no server id, so they can't be ordered yet
        showAppToast(
          'pw_product_not_orderable'.tr,
          backgroundColor: const Color(0xFFEF4444),
        );
        return;
      }
      _adding = true;
      setState(() => _addingProductId = productId);
      try {
        // Save the item on the server first; only update the local cart bar after success
        await Get.find<WaterRepository>().addToCart(
          waterVendorId: (widget.supplier['vendorId'] as int?) ?? 0,
          productId: productId,
          language: apiLanguageCode(),
        );
      } on ApiException catch (error) {
        if (!mounted) return;
        showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
        return;
      } finally {
        _adding = false;
        if (mounted) setState(() => _addingProductId = null);
      }
      if (!mounted) return;
      setState(() {
        showCartBar = true;
        lastAddedItem = item;
      });
      unawaited(_refreshCartTotals());
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>().setCartItem(
          storeName: widget.supplier['name'] ?? widget.supplier['title'] ?? '',
          itemName: item['title']?.toString(),
          itemPortion:
              item['bottleTag']?.toString() ??
              item['sizeTag']?.toString() ??
              '',
          basePrice: parsePrice(item['price']?.toString() ?? ''),
          itemImage: item['image']?.toString(),
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'pw_added_to_cart'.trParams({'name': '${item['title']}'}),
            style: AppFonts.outfit(),
          ),
          backgroundColor: const Color(0xFFFF5216),
          duration: const Duration(seconds: 2),
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        showWaterProductDetailsSheet(context, item, onAdd: handleAdd);
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Area Container with Tags
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: Container(
                    height: 130,
                    width: double.infinity,
                    color: const Color(0xFFEBF4FE),
                    padding: const EdgeInsets.all(12),
                    child: AutoSlideNetworkImages(
                      images: foodGalleryImages(item),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),

                // Discount Tag (Top Left)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5216),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      item['discount'] as String,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                // Bottom Tags Overlaid on Image Container
                Positioned(
                  bottom: 8,
                  left: 8,
                  right: 8,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBE6DB),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item['bottleTag'] as String,
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFBE6DB),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item['sizeTag'] as String,
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Details Area. Expanded + Spacer pin the button row to the card
            // bottom, so ADD lines up across cards whatever the title length.
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['title'] as String,
                      style: AppFonts.outfit(
                        color: const Color(0xFF1A1A1A),
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      // Two lines so the pack size, e.g. "(Pack of 12)", is not cut
                      // off: without it 0.5 L at 110 MRU looks dearer than 1.5 L at 90.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),

                    // Rating & Reviews
                    Row(
                      children: [
                        const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFFFB800),
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          item['rating'] as String,
                          style: AppFonts.outfit(
                            color: const Color(0xFF1A1A1A),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          item['reviews'] as String,
                          style: AppFonts.outfit(
                            color: const Color(0xFF7A6A60),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Price Row
                    Row(
                      children: [
                        Text(
                          item['price'] as String,
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          item['originalPrice'] as String,
                          style: AppFonts.outfit(
                            color: const Color(0xFFA59A94),
                            fontSize: 10,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Spacer(),

                    // Action Buttons (SUBSCRIBE & ADD); Subscribe only when
                    // the supplier has a plan for this product (W-05).
                    Row(
                      children: [
                        if (_planProductIds.contains(
                          int.tryParse('${item['productId']}'),
                        )) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Get.to(
                                  () => WaterProductSubscriptionScreen(
                                    product: Map<String, dynamic>.from(item),
                                    supplier: Map<String, dynamic>.from(
                                      widget.supplier,
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFFF5216),
                                    width: 1.0,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'pw_subscribe_caps'.tr,
                                    style: AppFonts.outfit(
                                      color: const Color(0xFFFF5216),
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: GestureDetector(
                            onTap: handleAdd,
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              decoration: BoxDecoration(
                                gradient: _supplierNotAccepting
                                    ? null
                                    : const LinearGradient(
                                        colors: [
                                          Color(0xFFFF5216),
                                          Color(0xFFFFAE00),
                                        ],
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                      ),
                                color: _supplierNotAccepting
                                    ? const Color(0xFFA59A94)
                                    : null,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFFFF5216,
                                    ).withValues(alpha: 0.25),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child:
                                  _addingProductId != null &&
                                      '$_addingProductId' ==
                                          '${item['productId']}'
                                  ? const Center(
                                      child: SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.6,
                                          color: Colors.white,
                                        ),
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
                                          _supplierNotAccepting
                                              ? 'pw_closed_caps'.tr
                                              : 'pw_add_caps'.tr,
                                          style: AppFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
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

/// The rating to show; missing, "0" or "0.0" is '' so the star chip is hidden.
String _ratingText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return '';
  return double.tryParse(text) == 0 ? '' : text;
}
