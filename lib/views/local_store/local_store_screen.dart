import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../controllers/select_location_controller.dart';
import '../select_location_screen.dart';
import '../rewards_referral_screen.dart';
import '../../core/network/api_exception.dart';
import '../../models/grocery_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/toast_helper.dart';
import '../grocery/grocery_details_screen.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/store_map_button.dart';
import '../../widgets/see_all_button.dart';
import '../widgets/search_camera_button.dart';

import '../../utils/app_fonts.dart';
import '../../utils/wallet_chip.dart';
import '../../utils/store_labels.dart';

class LocalStoreScreen extends StatefulWidget {
  const LocalStoreScreen({super.key});

  @override
  State<LocalStoreScreen> createState() => _LocalStoreScreenState();
}

class _LocalStoreScreenState extends State<LocalStoreScreen> {
  int _bannerIndex = 0;
  final PageController _bannerController = PageController();
  int _selectedCategoryIndex = 0;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _searchAnchorKey = GlobalKey();
  bool _showStickySearch = false;

  /// search bar height (48) + small padding
  static const double _stickyExtent = 56;

  final List<String> banners = [
    'lib/assets/images/Local store banner.png',
    'lib/assets/images/Local store banner.png',
    'lib/assets/images/Local store banner.png',
  ];

  final List<Map<String, dynamic>> categories = [
    {
      'label': 'All',
      'key': 'st_cat_all',
      'icon': 'lib/assets/images/All.png',
      'gradient': const LinearGradient(
        colors: [Color(0xFFFE5102), Color(0xFFFFAE00)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    },
    {
      'label': 'Bakery',
      'key': 'st_cat_bakery',
      'icon': 'lib/assets/images/croissant.png',
      'gradient': const LinearGradient(
        colors: [Color.fromARGB(255, 180, 142, 105), Color(0xFFFFFFFF)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    },
    {
      'label': 'Spice Trade',
      'key': 'st_cat_spice_trade',
      'icon': 'lib/assets/images/Spices.png',
      'gradient': const LinearGradient(
        colors: [Color.fromARGB(255, 180, 142, 105), Color(0xFFFFFFFF)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    },
    {
      'label': 'Florist',
      'key': 'st_cat_florist',
      'icon': 'lib/assets/images/Flowers.png',
      'gradient': const LinearGradient(
        colors: [Color.fromARGB(255, 180, 142, 105), Color(0xFFFFFFFF)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    },
    {
      'label': 'Fish Market',
      'key': 'st_cat_fish_market',
      'icon': 'lib/assets/images/Fish.png',
      'gradient': const LinearGradient(
        colors: [Color.fromARGB(255, 180, 142, 105), Color(0xFFFFFFFF)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    },
    {
      'label': 'Stationery',
      'key': 'st_cat_stationery',
      'icon': 'lib/assets/images/Stationery.png',
      'gradient': const LinearGradient(
        colors: [Color.fromARGB(255, 180, 142, 105), Color(0xFFFFFFFF)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    },
  ];

  List<Map<String, dynamic>> nearbyStores = const [];
  // "See All" next to Local Stores Nearby jumps to the full list below.
  final _browseAllKey = GlobalKey();
  List<Map<String, dynamic>> allStores = const [];
  bool _storesLoading = true;

  Future<void> _loadStores() async {
    const tag = GroceryRepository.localStoreTag;
    if (!Get.isRegistered<GroceryRepository>(tag: tag)) {
      setState(() => _storesLoading = false);
      return;
    }
    setState(() => _storesLoading = true);
    try {
      final stores = await Get.find<GroceryRepository>(tag: tag)
          .fetchLocalStores(
            latitude: SelectLocationController.selectedLatitude,
            longitude: SelectLocationController.selectedLongitude,
            language: apiLanguageCode(),
          );
      if (!mounted) return;
      setState(() {
        allStores = stores
            .map((store) => {...store, 'subtitle': store['category']})
            .toList();
        nearbyStores = allStores.take(5).toList();
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _storesLoading = false);
    }
  }

  Widget _storeImage(
    String path, {
    BoxFit fit = BoxFit.cover,
    ImageErrorWidgetBuilder? errorBuilder,
  }) {
    if (path.startsWith('http')) {
      return Image.network(path, fit: fit, errorBuilder: errorBuilder);
    }
    return Image.asset(path, fit: fit, errorBuilder: errorBuilder);
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _loadStores();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!mounted) return;
    final ctx = _searchAnchorKey.currentContext;
    if (ctx == null) return;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final shouldShow = top <= MediaQuery.paddingOf(context).top;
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
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            const Icon(
              Icons.search_rounded,
              color: Color(0xFFA0938A),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  hintText: 'st_search_hint'.tr,
                  hintStyle: AppFonts.outfit(
                    color: const Color(0xFFA0938A),
                    fontSize: 13,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            SearchCameraButton(
              controller: _searchController,
              child: const Icon(
                Icons.qr_code_scanner_rounded,
                color: Color(0xFFA0938A),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: Color(0xFFFDECE2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.tune_rounded,
                color: Color(0xFFFF5216),
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFFFF7F2),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFFF7F2),
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              children: [
                                AppBackButton(
                                  onTap: () => Navigator.pop(context),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () async {
                                      await Get.to(
                                        () => const SelectLocationScreen(),
                                      );
                                      if (mounted) setState(() {});
                                    },
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.home_outlined,
                                          color: Color(0xFFFF5216),
                                          size: 22,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                    'st_deliver_to_colon'.tr,
                                                    style: AppFonts.outfit(
                                                      color: const Color(
                                                        0xFF8C7D73,
                                                      ),
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      SelectLocationController
                                                          .deliveryLabel
                                                          .value,
                                                      style: AppFonts.outfit(
                                                        color: const Color(
                                                          0xFF2C2520,
                                                        ),
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 2),
                                                  const Icon(
                                                    Icons
                                                        .keyboard_arrow_down_rounded,
                                                    color: Color(0xFF2C2520),
                                                    size: 16,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => Get.to(
                                    () => const RewardsReferralScreen(),
                                  ),
                                  child: Container(
                                    height: 36,
                                    padding:
                                        const EdgeInsetsDirectional.fromSTEB(
                                          4,
                                          4,
                                          6,
                                          4,
                                        ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF5216),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: Image.asset(
                                            'lib/assets/images/wallet_home.png',
                                            width: 16,
                                            height: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          walletChipText(),
                                          style: AppFonts.outfit(
                                            color: Colors.white,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Title: Local Stores
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'st_local_stores'.tr,
                              style: AppFonts.outfit(
                                color: const Color(0xFF2C2520),
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Banner carousel
                          SizedBox(
                            height: 145,
                            child: PageView.builder(
                              controller: _bannerController,
                              itemCount: banners.length,
                              onPageChanged: (index) {
                                setState(() {
                                  _bannerIndex = index;
                                });
                              },
                              itemBuilder: (context, index) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: Image.asset(
                                      banners[index],
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              Container(
                                                color: const Color(0xFFFEDDC7),
                                                child: Center(
                                                  child: Icon(
                                                    Icons.storefront_rounded,
                                                    size: 50,
                                                    color: const Color(
                                                      0xFFFF5216,
                                                    ).withValues(alpha: 0.5),
                                                  ),
                                                ),
                                              ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Banner indicator dots
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              banners.length,
                              (index) => AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                width: _bannerIndex == index ? 24 : 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _bannerIndex == index
                                      ? const Color(0xFFFF5216)
                                      : const Color(0xFFE5D5C9),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Pins when scrolled: search
                          KeyedSubtree(
                            key: _searchAnchorKey,
                            child: _showStickySearch
                                ? const SizedBox(height: _stickyExtent)
                                : _buildSearchBar(),
                          ),

                          const SizedBox(height: 20),

                          // 5. Category Icons Grid matching Pharmacy screen design
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: categories.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    crossAxisSpacing: 12,
                                    mainAxisSpacing: 16,
                                    childAspectRatio: 1.30,
                                  ),
                              itemBuilder: (context, index) {
                                final cat = categories[index];
                                final isSelected =
                                    _selectedCategoryIndex == index;

                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedCategoryIndex = index;
                                    });
                                  },
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      // 1. Card Background (Starts 16px from top)
                                      Positioned(
                                        top: 16,
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            gradient: isSelected
                                                ? const LinearGradient(
                                                    colors: [
                                                      Color(0xFFFE5102),
                                                      Color(0xFFFFAE00),
                                                    ],
                                                    begin: Alignment.topLeft,
                                                    end: Alignment.bottomRight,
                                                  )
                                                : (cat['gradient']
                                                      as Gradient?),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.04,
                                                ),
                                                blurRadius: 6,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          padding: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          alignment: Alignment.bottomCenter,
                                          child: Text(
                                            (cat['key'] as String).tr,
                                            style: AppFonts.outfit(
                                              color: isSelected
                                                  ? Colors.white
                                                  : const Color(0xFF2C2520),
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                      // 2. Overlapping Illustration Image
                                      Positioned(
                                        top: (cat['label'] == 'All')
                                            ? 12
                                            : (cat['label'] == 'Stationery'
                                                  ? -2
                                                  : 0),
                                        left: (cat['label'] == 'All')
                                            ? 0
                                            : (cat['label'] == 'Stationery'
                                                  ? 18
                                                  : 24),
                                        right: (cat['label'] == 'All')
                                            ? 0
                                            : (cat['label'] == 'Stationery'
                                                  ? 18
                                                  : 24),
                                        bottom: (cat['label'] == 'All')
                                            ? 22
                                            : 22,
                                        child: (cat['label'] == 'All')
                                            ? Center(
                                                child: Image.asset(
                                                  cat['icon'] as String,
                                                  width: 28,
                                                  height: 28,
                                                  color: isSelected
                                                      ? Colors.white
                                                      : const Color(0xFFFF5216),
                                                ),
                                              )
                                            : Image.asset(
                                                cat['icon'] as String,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, _, _) =>
                                                    const Icon(
                                                      Icons.store_rounded,
                                                      color: Color(0xFFFF5216),
                                                      size: 24,
                                                    ),
                                              ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 24),

                          // 6. "Local Stores Nearby" Header
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'st_local_stores_nearby'.tr,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFF2C2520),
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SeeAllButton(
                                  onTap: () {
                                    final target = _browseAllKey.currentContext;
                                    if (target == null) return;
                                    Scrollable.ensureVisible(
                                      target,
                                      duration: const Duration(
                                        milliseconds: 350,
                                      ),
                                      curve: Curves.easeOut,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 12),

                          // Local Stores Nearby Horizontal List
                          SizedBox(
                            height: 240,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              itemCount: nearbyStores.length,
                              itemBuilder: (context, index) {
                                final store = nearbyStores[index];
                                return _buildHorizontalStoreCard(store);
                              },
                            ),
                          ),

                          const SizedBox(height: 24),

                          // 7. "Browse All Stores" Header
                          Padding(
                            key: _browseAllKey,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'st_browse_all_stores'.tr,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFF2C2520),
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const StoreMapButton(),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Browse All Stores Vertical List
                          if (_storesLoading || allStores.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: _storesLoading
                                    ? const CircularProgressIndicator(
                                        color: Color(0xFFFF5216),
                                      )
                                    : Text(
                                        'st_no_local_stores'.tr,
                                        style: AppFonts.outfit(
                                          color: const Color(0xFFA59A94),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: allStores.length,
                                itemBuilder: (context, index) {
                                  final store = allStores[index];
                                  return _buildVerticalStoreCard(store);
                                },
                              ),
                            ),

                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_showStickySearch)
              Positioned(
                top: MediaQuery.paddingOf(context).top,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: const Color(0xFFFFF7F2),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    child: _buildSearchBar(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Horizontal Store Card
  Widget _buildHorizontalStoreCard(Map<String, dynamic> store) {
    final isClosed = store['isClosed'] == true;
    final opensAt = (store['opensAt'] ?? '10 AM').toString();

    return GestureDetector(
      onTap: () {
        Get.to(() => GroceryDetailsScreen(store: store));
      },
      child: Container(
        width: 250,
        margin: const EdgeInsetsDirectional.only(end: 14),
        decoration: BoxDecoration(
          color: isClosed ? Colors.white.withValues(alpha: 0.72) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Stack
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: SizedBox(
                    height: 130,
                    width: double.infinity,
                    child: isClosed
                        ? ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: 6,
                              sigmaY: 6,
                              tileMode: TileMode.clamp,
                            ),
                            child: ColorFiltered(
                              colorFilter: ColorFilter.mode(
                                Colors.black.withValues(alpha: 0.22),
                                BlendMode.darken,
                              ),
                              child: _storeImage(
                                store['image'],
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: const Color(0xFFF3E7DC),
                                  child: const Icon(
                                    Icons.storefront_rounded,
                                    size: 40,
                                    color: Color(0xFFFF5216),
                                  ),
                                ),
                              ),
                            ),
                          )
                        : _storeImage(
                            store['image'],
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: const Color(0xFFF3E7DC),
                              child: const Icon(
                                Icons.storefront_rounded,
                                size: 40,
                                color: Color(0xFFFF5216),
                              ),
                            ),
                          ),
                  ),
                ),

                if (isClosed)
                  Positioned.fill(
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                        child: Container(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                  ),

                // Top Left Badges (Discount + Rating)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF5216),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          store['discount'],
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFFFAE00),
                              size: 12,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              ratingLabel(store['rating']),
                              style: AppFonts.outfit(
                                color: const Color(0xFF2C2520),
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Favorite Heart Button Top Right
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        store['isFavorite'] = !(store['isFavorite'] ?? false);
                      });
                    },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        store['isFavorite'] == true
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: store['isFavorite'] == true
                            ? const Color(0xFFFF5216)
                            : const Color(0xFF2C2520),
                        size: 16,
                      ),
                    ),
                  ),
                ),

                // Points Badge Bottom Left on Image
                PositionedDirectional(
                  bottom: 8,
                  start: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Text('🪙', style: TextStyle(fontSize: 10)),
                        const SizedBox(width: 4),
                        Text(
                          store['points'],
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (isClosed)
                  Positioned.fill(child: _buildClosedOverlay(opensAt)),
              ],
            ),

            // Card Text Details
            ClipRect(
              child: BackdropFilter(
                filter: isClosed
                    ? ImageFilter.blur(sigmaX: 12, sigmaY: 12)
                    : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
                child: Container(
                  width: double.infinity,
                  color: isClosed
                      ? const Color(0xFFE8E8E8).withValues(alpha: 0.78)
                      : Colors.white,
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store['name'],
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        store['subtitle'],
                        style: AppFonts.outfit(
                          color: const Color(0xFF8C7D73),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: Color(0xFFFF5216),
                            size: 13,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            store['time'],
                            style: AppFonts.outfit(
                              color: const Color(0xFF6B635C),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.location_on_outlined,
                            color: Color(0xFFFF5216),
                            size: 13,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            store['dist'],
                            style: AppFonts.outfit(
                              color: const Color(0xFF6B635C),
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClosedOverlay(String opensAt) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFD30000),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'st_closed'.tr,
                  style: AppFonts.outfit(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'st_opens_at'.trParams({
                        'time': openingTimeLabel(opensAt),
                      }),
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -3),
            child: Transform.rotate(
              angle: 45 * 3.14159 / 180,
              child: Container(
                width: 8,
                height: 8,
                color: const Color(0xFFD30000),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Vertical Store Card
  Widget _buildVerticalStoreCard(Map<String, dynamic> store) {
    return GestureDetector(
      onTap: () {
        Get.to(() => GroceryDetailsScreen(store: store));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image Stack
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: _storeImage(
                      store['image'],
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: const Color(0xFFF3E7DC),
                        child: const Icon(
                          Icons.storefront_rounded,
                          size: 40,
                          color: Color(0xFFFF5216),
                        ),
                      ),
                    ),
                  ),
                ),

                // Top Left Badges (Discount + Rating)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF5216),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          store['discount'],
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFFFAE00),
                              size: 13,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              ratingLabel(store['rating']),
                              style: AppFonts.outfit(
                                color: const Color(0xFF2C2520),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Favorite Heart Button Top Right
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        store['isFavorite'] = !(store['isFavorite'] ?? false);
                      });
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        store['isFavorite'] == true
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: store['isFavorite'] == true
                            ? const Color(0xFFFF5216)
                            : const Color(0xFF2C2520),
                        size: 18,
                      ),
                    ),
                  ),
                ),

                // Points Badge Bottom Left on Image
                PositionedDirectional(
                  bottom: 10,
                  start: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Text('🪙', style: TextStyle(fontSize: 11)),
                        const SizedBox(width: 5),
                        Text(
                          store['points'],
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Card Text Details
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store['name'],
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    store['subtitle'],
                    style: AppFonts.outfit(
                      color: const Color(0xFF8C7D73),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.access_time_rounded,
                        color: Color(0xFFFF5216),
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        store['time'],
                        style: AppFonts.outfit(
                          color: const Color(0xFF6B635C),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFFFF5216),
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        store['dist'],
                        style: AppFonts.outfit(
                          color: const Color(0xFF6B635C),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
