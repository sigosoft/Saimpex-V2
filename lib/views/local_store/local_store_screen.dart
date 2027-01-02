import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../controllers/home_controller.dart';
import '../../controllers/select_location_controller.dart';
import '../select_location_screen.dart';
import '../wallet_screen.dart';
import '../../core/network/api_exception.dart';
import '../../models/grocery_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/toast_helper.dart';
import '../grocery/grocery_details_screen.dart';
import '../../widgets/app_back_button.dart';
import '../../widgets/store_map_button.dart';
import '../store_map_screen.dart';
import '../../widgets/see_all_button.dart';
import '../widgets/search_camera_button.dart';
import '../widgets/search_mic_button.dart';

import '../../utils/app_fonts.dart';
import '../../utils/category_selection.dart';
import '../../utils/guest_gate.dart';
import '../widgets/rating_offer_badges.dart';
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

  /// Moves the one search bar between the page and the pinned place. A new bar
  /// there would drop the keyboard and stop the mic in the middle of a phrase
  /// (the spoken words shorten the list, which scrolls the page back).
  final GlobalKey _searchBarKey = GlobalKey();
  String _searchText = '';

  /// search bar height (48) + small padding
  static const double _stickyExtent = 56;

  /// The pinned search bar: 48 with 8 above and below.
  static const double _pinnedBarHeight = 64;

  final List<String> banners = [
    'lib/assets/images/Local store banner.png',
    'lib/assets/images/Local store banner.png',
    'lib/assets/images/Local store banner.png',
  ];

  /// "All" first, then the categories the server has (loaded in initState).
  List<Map<String, dynamic>> categories = [
    {
      'label': 'All',
      'key': 'st_cat_all',
      'icon': 'lib/assets/images/All.png',
      // Neutral when not selected: the selected tile alone is orange.
      'gradient': const LinearGradient(
        colors: [Color(0xFFF6F6F6), Color(0xFFE8E8E8)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
    },
  ];

  List<Map<String, dynamic>> nearbyStores = const [];
  // "See All" next to Local Stores Nearby jumps to the full list below.
  final _browseAllKey = GlobalKey();
  List<Map<String, dynamic>> allStores = const [];

  /// The stores matching the search box (name or category), or all.
  List<Map<String, dynamic>> _matching(List<Map<String, dynamic>> stores) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return stores;
    return [
      for (final store in stores)
        if ('${store['name'] ?? ''} ${store['category'] ?? ''}'
            .toLowerCase()
            .contains(query))
          store,
    ];
  }

  List<Map<String, dynamic>> get _shownAll => _matching(allStores);

  List<Map<String, dynamic>> get _shownNearby => _matching(nearbyStores);
  bool _storesLoading = true;
  int? _selectedCategoryId;

  // Latest request wins: a slow answer for the previous category or address
  // must not replace the current one.
  int _storesRequest = 0;

  /// Replaces the fixed tiles with the server's categories (R2-BUG-030).
  Future<void> _loadCategories() async {
    const tag = GroceryRepository.localStoreTag;
    if (!Get.isRegistered<GroceryRepository>(tag: tag)) return;
    try {
      final fetched = await Get.find<GroceryRepository>(tag: tag)
          .fetchLocalStoreCategories(
            latitude: SelectLocationController.selectedLatitude,
            longitude: SelectLocationController.selectedLongitude,
            language: apiLanguageCode(),
          );
      if (!mounted) return;
      final hadCategory = _selectedCategoryId != null;
      setState(() {
        categories = [
          categories.first,
          for (final category in fetched)
            {
              'label': category['name'],
              'name': category['name'],
              'id': category['id'],
              'icon': category['image'],
              // Neutral like the Pharmacy tiles: only the selected tile is
              // orange, and the photos don't clash with a coloured tile.
              'gradient': const LinearGradient(
                colors: [Color(0xFFF6F6F6), Color(0xFFE8E8E8)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            },
        ];
        _selectedCategoryIndex = selectedCategoryIndex(
          categories,
          _selectedCategoryId,
        );
        if (_selectedCategoryIndex == 0) _selectedCategoryId = null;
      });
      // The picked category isn't sold near the new address: back to "All".
      if (hadCategory && _selectedCategoryId == null) _loadStores();
    } on ApiException {
      // Keeps just "All"; the stores below still load.
    }
  }

  Future<void> _loadStores() async {
    const tag = GroceryRepository.localStoreTag;
    if (!Get.isRegistered<GroceryRepository>(tag: tag)) {
      setState(() => _storesLoading = false);
      return;
    }
    setState(() => _storesLoading = true);
    final request = ++_storesRequest;
    final categoryId = _selectedCategoryId;
    try {
      final repo = Get.find<GroceryRepository>(tag: tag);
      final latitude = SelectLocationController.selectedLatitude;
      final longitude = SelectLocationController.selectedLongitude;
      final language = apiLanguageCode();
      List<Map<String, dynamic>> stores;
      if (categoryId == null) {
        stores = await repo.fetchLocalStores(
          latitude: latitude,
          longitude: longitude,
          language: language,
        );
      } else {
        // A category tile: the server filters the stores (R2-BUG-030).
        stores = await repo.fetchLocalStoresByCategory(
          categoryId: categoryId,
          latitude: latitude,
          longitude: longitude,
          language: language,
        );
      }
      // The customer tapped another tile meanwhile: drop this answer.
      if (!mounted || request != _storesRequest) return;
      setState(() {
        allStores = stores
            .map((store) => {...store, 'subtitle': store['category']})
            .toList();
        nearbyStores = allStores.take(5).toList();
      });
    } on ApiException catch (error) {
      if (!mounted || request != _storesRequest) return;
      // Not the stores of another category or address.
      setState(() => allStores = nearbyStores = const []);
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted && request == _storesRequest) {
        setState(() => _storesLoading = false);
      }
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
    _searchController.addListener(_handleSearchText);
    _loadStores();
    _loadCategories();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  /// Filters the stores by name or category as the text changes, typed or
  /// spoken: the mic sets the controller, which does not fire `onChanged`.
  void _handleSearchText() {
    if (_searchController.text == _searchText) return;
    setState(() => _searchText = _searchController.text);
  }

  /// See All and the banner's "Shop Local Now": down to the full list.
  void _showAllStores() {
    final target = _browseAllKey.currentContext?.findRenderObject();
    if (target == null || !_scrollController.hasClients) return;
    // Stops below the pinned search bar, which covered the list's title and
    // the Store Map button.
    final top =
        RenderAbstractViewport.of(target).getOffsetToReveal(target, 0).offset -
        _pinnedBarHeight;
    _scrollController.animateTo(
      top.clamp(0.0, _scrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
    );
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
      key: _searchBarKey,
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
                textInputAction: TextInputAction.search,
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
              child: Image.asset(
                'lib/assets/images/Camera.png',
                width: 18,
                height: 18,
                color: Colors.black,
              ),
            ),
            const SizedBox(width: 12),
            // No onSearch: the page filters as the text changes.
            SearchMicButton(
              controller: _searchController,
              size: 26,
              iconSize: 16,
              idleColor: const Color(0xFFFFF0EA),
            ),
          ],
        ),
      ),
    );
  }

  /// Local store hearts are the customer's saved favourites (customer/
  /// favourites), shown in My Favourites and kept after leaving the screen;
  /// they were only a flag on the card and reset every time.
  bool _isFavourite(Map<String, dynamic> store) {
    if (!Get.isRegistered<HomeController>()) return false;
    return Get.find<HomeController>().isLiked('${store['id'] ?? ''}');
  }

  void _toggleFavourite(Map<String, dynamic> store) {
    if (!Get.isRegistered<HomeController>()) return;
    Get.find<HomeController>().toggleLike('${store['id'] ?? ''}', {
      ...store,
      // My Favourites opens it as a local store again.
      'vertical': 'local_store',
    });
  }

  @override
  Widget build(BuildContext context) {
    // A shorter list (a search or a category) moves the page back without a
    // scroll event: the search bar stayed pinned over the top of the page.
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (_) {
        _handleScroll();
        return false;
      },
      child: _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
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
                                      if (await pickDeliveryLocation() &&
                                          mounted) {
                                        _loadCategories();
                                        _loadStores();
                                      }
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
                                                      // A Latin address in Arabic was cut at both ends.
                                                      textDirection:
                                                          textDirectionOf(
                                                            SelectLocationController
                                                                .deliveryLabel
                                                                .value,
                                                          ),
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
                                  // The chip shows the wallet balance, so it
                                  // opens the wallet like on Home (it opened
                                  // Rewards).
                                  onTap: () {
                                    if (!GuestGate.ensureLoggedIn()) return;
                                    Get.to(() => const WalletScreen());
                                  },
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
                                  // The picture has a "Shop Local Now" button
                                  // (it did nothing).
                                  child: GestureDetector(
                                    onTap: _showAllStores,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: Image.asset(
                                        banners[index],
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Container(
                                                  color: const Color(
                                                    0xFFFEDDC7,
                                                  ),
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
                              // No status-bar inset above an embedded grid.
                              padding: EdgeInsets.zero,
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
                                    if (_selectedCategoryIndex == index) return;
                                    setState(() {
                                      _selectedCategoryIndex = index;
                                      _selectedCategoryId = cat['id'] as int?;
                                    });
                                    _loadStores();
                                  },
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
                                          : (cat['gradient'] as Gradient?),
                                      borderRadius: BorderRadius.circular(18),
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
                                    padding: const EdgeInsets.fromLTRB(
                                      6,
                                      8,
                                      6,
                                      8,
                                    ),
                                    child: Column(
                                      children: [
                                        // The same picture box on every tile,
                                        // fully inside it (no overflow). The
                                        // admin uploads photos, so they are
                                        // cropped to a rounded square.
                                        Expanded(
                                          child: Center(
                                            child: (cat['label'] == 'All')
                                                ? Image.asset(
                                                    cat['icon'] as String,
                                                    width: 28,
                                                    height: 28,
                                                    color: isSelected
                                                        ? Colors.white
                                                        : const Color(
                                                            0xFFFF5216,
                                                          ),
                                                  )
                                                : AspectRatio(
                                                    aspectRatio: 1,
                                                    child: ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                      child: _storeImage(
                                                        cat['icon']
                                                                as String? ??
                                                            '',
                                                        fit: BoxFit.cover,
                                                        errorBuilder:
                                                            (
                                                              _,
                                                              _,
                                                              _,
                                                            ) => const Icon(
                                                              Icons
                                                                  .store_rounded,
                                                              color: Color(
                                                                0xFFFF5216,
                                                              ),
                                                              size: 24,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        // One line, scaled down to fit long
                                        // names in every language.
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            ((cat['name'] as String?) ??
                                                (cat['key'] as String).tr),
                                            maxLines: 1,
                                            textAlign: TextAlign.center,
                                            style: AppFonts.outfit(
                                              color: isSelected
                                                  ? Colors.white
                                                  : const Color(0xFF2C2520),
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              height: 1.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Hidden with no store to show: its empty space pushed
                          // the "no local stores" message off the screen.
                          if (_shownNearby.isNotEmpty) ...[
                            // 6. "Local Stores Nearby" Header
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'st_local_stores_nearby'.tr,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFF2C2520),
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  SeeAllButton(onTap: _showAllStores),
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
                                itemCount: _shownNearby.length,
                                itemBuilder: (context, index) {
                                  final store = _shownNearby[index];
                                  return _buildHorizontalStoreCard(store);
                                },
                              ),
                            ),

                            const SizedBox(height: 24),
                          ],
                          // 7. "Browse All Stores" Header
                          Padding(
                            key: _browseAllKey,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'st_browse_all_stores'.tr,
                                    style: AppFonts.outfit(
                                      color: const Color(0xFF2C2520),
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                StoreMapButton(
                                  // The listed stores on a map; a pin opens
                                  // the store (the button did nothing).
                                  onTap: () => Get.to(
                                    () => StoreMapScreen(
                                      stores: allStores,
                                      onOpen: (store) => Get.to(
                                        () =>
                                            GroceryDetailsScreen(store: store),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 14),

                          // Browse All Stores Vertical List
                          if (_storesLoading || _shownAll.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 28),
                              child: Center(
                                child: _storesLoading
                                    ? const CircularProgressIndicator(
                                        color: Color(0xFFFF5216),
                                      )
                                    : Text(
                                        // Stores near you, none matching the
                                        // search box.
                                        allStores.isNotEmpty
                                            ? 'search_no_results'.trParams({
                                                'query': _searchText.trim(),
                                              })
                                            : 'st_no_local_stores'.tr,
                                        textAlign: TextAlign.center,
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
                                itemCount: _shownAll.length,
                                itemBuilder: (context, index) {
                                  final store = _shownAll[index];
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
    final opensAt = (store['opensAt'] ?? '').toString();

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

                // Top Left Badges (Rating, then the offer)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  end: 42,
                  child: RatingOfferBadges(
                    rating: ratingLabel(store['rating']),
                    discount: '${store['discount'] ?? ''}'.trim(),
                  ),
                ),

                // Favorite Heart Button Top Right
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: GestureDetector(
                    onTap: () => setState(() => _toggleFavourite(store)),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isFavourite(store)
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: _isFavourite(store)
                            ? const Color(0xFFFF5216)
                            : const Color(0xFF2C2520),
                        size: 16,
                      ),
                    ),
                  ),
                ),

                // Points Badge Bottom Left on Image
                if ('${store['points'] ?? ''}'.trim().isNotEmpty)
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
                if (opensAt.trim().isNotEmpty) const SizedBox(height: 2),
                if (opensAt.trim().isNotEmpty)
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

                // Top Left Badges (Rating, then the offer)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  end: 48,
                  child: RatingOfferBadges(
                    rating: ratingLabel(store['rating']),
                    discount: '${store['discount'] ?? ''}'.trim(),
                  ),
                ),

                // Favorite Heart Button Top Right
                PositionedDirectional(
                  top: 10,
                  end: 10,
                  child: GestureDetector(
                    onTap: () => setState(() => _toggleFavourite(store)),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isFavourite(store)
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: _isFavourite(store)
                            ? const Color(0xFFFF5216)
                            : const Color(0xFF2C2520),
                        size: 18,
                      ),
                    ),
                  ),
                ),

                // Points Badge Bottom Left on Image
                if ('${store['points'] ?? ''}'.trim().isNotEmpty)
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
