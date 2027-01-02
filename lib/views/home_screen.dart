import '../widgets/motion.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../utils/guest_gate.dart';
import '../controllers/home_controller.dart';
import '../controllers/select_location_controller.dart';
import '../core/network/api_constants.dart';
import 'category_screen.dart';
import 'under_30_min_screen.dart';
import '../utils/open_vendor_card.dart';
import 'water/water_screen.dart';
import 'services/car_wash_screen.dart';
import 'services/gas_screen.dart';
import 'services/home_cleaning_screen.dart';
import 'services/laundry_services_screen.dart';
import 'grocery/grocery_screen.dart';
import 'pharmacy/pharmacy_screen.dart';
import 'express/express_screen.dart';
import 'courier/courier_screen.dart';
import 'local_store/local_store_screen.dart';
import '../widgets/app_back_button.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/home_background_blend.dart';
import '../widgets/see_all_button.dart';
import 'main_shell_screen.dart';
import 'widgets/chatbot_head.dart';
import 'widgets/home_search_box.dart';
import 'select_location_screen.dart';
import 'notifications_screen.dart';
import 'wallet_screen.dart';
import 'restaurant_details_screen.dart';
import 'grocery/grocery_details_screen.dart';
import 'pharmacy/pharmacy_items_screen.dart';
import 'water/water_supplier_details_screen.dart';

import '../utils/app_fonts.dart';
import '../utils/order_details_opener.dart';
import '../utils/reorder.dart';
import 'widgets/net_image.dart';
import 'widgets/rating_offer_badges.dart';
import '../utils/store_labels.dart';

class HomeScreen extends StatelessWidget {
  final bool showBottomNav;

  const HomeScreen({super.key, this.showBottomNav = true});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(HomeController());
    if (!controller.homeLoaded.value && !controller.homeLoading.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.loadHome();
      });
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Container(
        color: const Color(0xFFFAF6F0),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              // 1. Scrollable Content Layer
              Column(
                children: [
                  Expanded(
                    // Pull down to reload every Home section (banners,
                    // trending, recent orders...). loadHome() shows its own
                    // error toast when the refresh fails.
                    child: RefreshIndicator(
                      color: const Color(0xFFFF5115),
                      onRefresh: controller.loadHome,
                      child: SingleChildScrollView(
                        // Always scrollable so the pull works even when the
                        // content is shorter than the screen.
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 120),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFFFDDCC9),
                                    Color(0xFFFDDCC9),
                                    Color(0xFFFAF6F0),
                                  ],
                                  stops: [0.0, 0.62, 1.0],
                                ),
                              ),
                              child: Column(
                                children: [
                                  _buildTopBlendContainer(context, controller),
                                  _buildCategoryGrid(controller),
                                ],
                              ),
                            ),

                            _buildNoDeliveryNotice(controller),

                            // Save More Today Section
                            _buildSaveMoreToday(),
                            const SizedBox(height: 12),

                            // Trending in Nouakchott
                            _buildTrendingSection(controller),
                            const SizedBox(height: 24),

                            // Recent Orders
                            _buildRecentOrdersSection(),
                            const SizedBox(height: 24),

                            // Under 30 Minutes
                            _buildUnder30MinSection(controller),

                            // Mid-page Grocery Banner Slider
                            _buildGroceryPromoBanner(controller),
                            const SizedBox(height: 12),

                            // Top Grocery Stores Near You
                            _buildTopGroceryStores(controller),

                            // Mid-page Pharmacy Banner Slider
                            _buildPharmacyPromoBanner(controller),
                            const SizedBox(height: 12),

                            // Trusted Pharmacies
                            _buildTrustedPharmacies(controller),

                            // Mid-page Water Banner Slider
                            _buildWaterPromoBanner(controller),
                            const SizedBox(height: 12),

                            // Top Rated Suppliers (Water)
                            _buildTopRatedSuppliers(controller),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // 2. Floating Bottom Navigation Bar Layer
              if (showBottomNav)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _buildBottomNavigationBar(controller),
                ),

              // 3. AI Chatbot Head (draggable overlay)
              const Positioned.fill(child: ChatBotHead()),
            ],
          ),
        ),
      ),
    );
  }

  /// Header through search, with orange in the top-right and bottom-left.
  Widget _buildTopBlendContainer(
    BuildContext context,
    HomeController controller,
  ) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(32),
        bottomRight: Radius.circular(32),
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFFFDDCC9))),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.05, -0.2),
                  radius: 1.15,
                  colors: [Color(0xF2FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: -100,
            end: -90,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color.fromARGB(
                      255,
                      255,
                      133,
                      62,
                    ).withValues(alpha: 0.95),
                    const Color.fromARGB(
                      255,
                      255,
                      102,
                      0,
                    ).withValues(alpha: 0.42),
                    const Color.fromARGB(
                      255,
                      255,
                      137,
                      58,
                    ).withValues(alpha: 0),
                  ],
                  stops: const [0.0, 0.46, 1.0],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            bottom: -100,
            start: -90,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFF5216).withValues(alpha: 0.92),
                    const Color(0xFFFF8A3D).withValues(alpha: 0.4),
                    const Color(0xFFFF8A3D).withValues(alpha: 0),
                  ],
                  stops: const [0.0, 0.46, 1.0],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
            child: Column(
              children: [
                _buildTopHeader(context),
                const SizedBox(height: 10),
                const _HomeTopBannerCarousel(),
                const SizedBox(height: 16),
                _buildSearchBox(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Top Header Row
  Widget _buildTopHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          // Delivery Details
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: pickDeliveryLocation,
              child: Row(
                children: [
                  Image.asset(
                    "lib/assets/images/Home.png",
                    width: 22,
                    height: 22,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'core_home_deliver_to'.tr,
                          style: AppFonts.outfit(
                            color: const Color(0xFF7A6A60),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Row(
                          children: [
                            Flexible(
                              child: Obx(
                                () => Text(
                                  SelectLocationController.deliveryLabel.value,
                                  // A Latin address in the Arabic app was cut
                                  // at its start ("…32PC+9MV, La Capi"): it
                                  // now runs in its own direction.
                                  textDirection: textDirectionOf(
                                    SelectLocationController
                                        .deliveryLabel
                                        .value,
                                  ),
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppFonts.outfit(
                                    color: const Color(0xFF2C2520),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Color(0xFF2C2520),
                              size: 18,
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
          // Wallet pill badge: opens the wallet (balance, history, top-up)
          GestureDetector(
            // A guest is asked to log in first; they could open the top-up
            // form and were asked only after typing an amount (CA-05).
            onTap: () {
              if (!GuestGate.ensureLoggedIn()) return;
              Get.to(() => const WalletScreen());
            },
            child: Container(
              height: 36,
              padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 6, 4),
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
                  Obx(() {
                    final home = Get.find<HomeController>();
                    final label = home.homeLoaded.value ? home.walletLabel : '';
                    if (label.isEmpty) return const SizedBox.shrink();
                    return Text(
                      label,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Notification Bell
          GestureDetector(
            onTap: () => Get.to(() => const NotificationsScreen()),
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFEAD8C9), width: 1),
              ),
              child: Obx(() {
                final count =
                    Get.find<HomeController>().unreadNotifications.value;
                final loaded = Get.find<HomeController>().homeLoaded.value;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      color: Color(0xFF2C2520),
                      size: 24,
                    ),
                    // Count of notifications not opened yet, like the cart
                    // badge; nothing once Notifications has been opened.
                    if (loaded && count > 0)
                      PositionedDirectional(
                        top: -7,
                        end: -9,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5216),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            // "99+" read "+99" in Arabic.
                            textDirection: TextDirection.ltr,
                            style: AppFonts.outfit(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(width: 10),
          // Profile Avatar
          const _HomeAvatar(),
        ],
      ),
    );
  }

  // Search Box
  Widget _buildSearchBox() {
    return const HomeSearchBox();
  }

  // Category Selector Grid
  Widget _buildCategoryGrid(HomeController controller) {
    return Obx(() {
      return _categoryGrid(controller, _verticalTiles(controller));
    });
  }

  Widget _categoryGrid(
    HomeController controller,
    List<Map<String, dynamic>> categories,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.builder(
        // Unset padding makes the grid add the status-bar height above the
        // first row; set the top gap explicitly to tighten it.
        padding: const EdgeInsets.only(top: 18),
        itemCount: categories.length,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 12,
          mainAxisSpacing: 16,
          childAspectRatio: 0.90,
        ),
        itemBuilder: (context, index) {
          final cat = categories[index];
          final slug = (cat['slug'] ?? '').toString();
          final isSelected = slug == 'all';
          return GestureDetector(
            onTap: () =>
                _openHomeVertical(slug, (cat['label'] ?? '').toString()),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // 1. Card Background (Starts 16px from top)
                Positioned(
                  top: 22,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? const LinearGradient(
                              colors: [Color(0xFFFE5102), Color(0xFFFFAE00)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : (cat['gradient'] as Gradient?),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.only(bottom: 8),
                    alignment: Alignment.bottomCenter,
                    child: Text(
                      cat['label'] as String,
                      style: AppFonts.outfit(
                        color: isSelected
                            ? Colors.white
                            : const Color(0xFF2C2520),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                // 2. Overlapping Illustration Image
                Positioned(
                  top: isSelected ? 22 : 0,
                  left: 4,
                  right: 4,
                  bottom: isSelected ? 28 : 22,
                  child: isSelected
                      ? Center(
                          child:
                              (cat['icon'] ?? '').toString().startsWith('http')
                              ? Image.network(
                                  cat['icon'] as String,
                                  width: 24,
                                  height: 24,
                                  color: Colors.white,
                                  errorBuilder: (_, _, _) => Image.asset(
                                    'lib/assets/images/All.png',
                                    width: 24,
                                    height: 24,
                                    color: Colors.white,
                                  ),
                                )
                              : Image.asset(
                                  (cat['icon'] as String?)?.isNotEmpty == true
                                      ? (cat['icon'] as String)
                                      : 'lib/assets/images/All.png',
                                  width: 24,
                                  height: 24,
                                  color: Colors.white,
                                ),
                        )
                      : _verticalIcon(cat),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// R2-BUG-043: the server only returns stores whose delivery radius covers
  /// the chosen location; when it returns none at all, say so instead of
  /// leaving every section empty.
  Widget _buildNoDeliveryNotice(HomeController controller) {
    return Obx(() {
      final none =
          controller.homeLoaded.value &&
          controller.homeTrending.isEmpty &&
          controller.homeUnder30.isEmpty &&
          controller.homeTopGrocery.isEmpty &&
          controller.homeTrusted.isEmpty &&
          controller.homeSuppliers.isEmpty;
      if (!none) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3EC),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.location_off_rounded,
                color: Color(0xFFFF5216),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'core_home_no_delivery'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  bool _homeBusy(HomeController controller) =>
      controller.homeLoading.value && !controller.homeLoaded.value;

  List<Map<String, dynamic>> _verticalTiles(HomeController controller) {
    const icons = <String, String>{
      'all': 'lib/assets/images/All.png',
      'food': 'lib/assets/images/Food.png',
      'grocery': 'lib/assets/images/Grocery.png',
      'pharmacy': 'lib/assets/images/Pharmacy.png',
      'water': 'lib/assets/images/Water.png',
      'courier': 'lib/assets/images/Courier.png',
      'express': 'lib/assets/images/Express.png',
      'local_store': 'lib/assets/images/Local Store.png',
      'services': 'lib/assets/images/cleaning_services.png',
    };
    if (controller.homeVerticals.isEmpty) {
      const defaultSlugs = [
        'all',
        'food',
        'grocery',
        'pharmacy',
        'water',
        'courier',
        'express',
        'local_store',
      ];
      const defaultLabels = {
        'all': 'core_home_vertical_all',
        'food': 'core_home_vertical_food',
        'grocery': 'core_home_vertical_grocery',
        'pharmacy': 'core_home_vertical_pharmacy',
        'water': 'core_home_vertical_water',
        'courier': 'core_home_vertical_courier',
        'express': 'core_home_vertical_express',
        'local_store': 'core_home_vertical_local_store',
      };
      return defaultSlugs
          .map(
            (slug) => {
              'label': defaultLabels[slug]?.tr ?? slug,
              'slug': slug,
              'icon': icons[slug] ?? 'lib/assets/images/All.png',
              'gradient': _verticalGradient(slug),
            },
          )
          .toList();
    }
    final tiles = <Map<String, dynamic>>[];
    for (final vertical in controller.homeVerticals) {
      final slug = vertical['slug']?.toString() ?? '';
      if (vertical['parentId'] != null && slug != 'local_store') continue;
      // Services opens from the bottom bar's Services button; the grid ends
      // at Local Store.
      if (slug == 'services') continue;
      final remote = vertical['icon']?.toString() ?? '';
      tiles.add({
        'label': (vertical['label']?.toString().isNotEmpty ?? false)
            ? vertical['label'].toString()
            : slug,
        'slug': slug,
        'icon': remote.startsWith('http')
            ? remote
            : (icons[slug] ?? 'lib/assets/images/All.png'),
        'gradient': _verticalGradient(slug),
      });
    }
    final expressIndex = tiles.indexWhere((tile) => tile['slug'] == 'express');
    final localIndex = tiles.indexWhere(
      (tile) => tile['slug'] == 'local_store',
    );
    if (expressIndex >= 0 &&
        localIndex >= 0 &&
        localIndex != expressIndex + 1) {
      final local = tiles.removeAt(localIndex);
      final insertAt = tiles.indexWhere((tile) => tile['slug'] == 'express');
      tiles.insert(insertAt + 1, local);
    }
    return tiles;
  }

  LinearGradient _verticalGradient(String slug) {
    const soft = <String, Color>{
      'food': Color.fromARGB(255, 247, 176, 114),
      'grocery': Color.fromARGB(255, 161, 229, 82),
      'pharmacy': Color.fromARGB(255, 184, 235, 255),
      'water': Color.fromARGB(255, 118, 212, 255),
      'courier': Color.fromARGB(255, 245, 173, 239),
      'express': Color.fromARGB(255, 255, 165, 10),
      'local_store': Color.fromARGB(255, 177, 159, 137),
      'services': Color.fromARGB(255, 196, 176, 245),
    };
    if (slug == 'all') {
      return const LinearGradient(
        colors: [Color(0xFFFE5102), Color(0xFFFFAE00)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    return LinearGradient(
      colors: [soft[slug] ?? const Color(0xFFE7DDD4), Colors.white],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
  }

  Widget _verticalIcon(Map<String, dynamic> cat) {
    final icon = (cat['icon'] ?? '').toString();
    final slug = (cat['slug'] ?? '').toString();
    const fallbackIcons = <String, String>{
      'all': 'lib/assets/images/All.png',
      'food': 'lib/assets/images/Food.png',
      'grocery': 'lib/assets/images/Grocery.png',
      'pharmacy': 'lib/assets/images/Pharmacy.png',
      'water': 'lib/assets/images/Water.png',
      'courier': 'lib/assets/images/Courier.png',
      'express': 'lib/assets/images/Express.png',
      'local_store': 'lib/assets/images/Local Store.png',
      'services': 'lib/assets/images/cleaning_services.png',
    };
    final fallback = fallbackIcons[slug] ?? 'lib/assets/images/All.png';

    if (icon.startsWith('http')) {
      return Image.network(
        icon,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Image.asset(fallback, fit: BoxFit.contain),
      );
    }
    if (icon.isNotEmpty) {
      return Image.asset(icon, fit: BoxFit.contain);
    }
    return Image.asset(fallback, fit: BoxFit.contain);
  }

  void _openHomeVertical(String slug, String label) {
    final controller = Get.find<HomeController>();
    switch (slug) {
      case 'grocery':
        Get.to(() => const GroceryScreen());
      // Service verticals have their own screens; without these cases they
      // fell through to the food category screen.
      case 'gas':
        Get.to(() => const GasScreen());
      case 'laundry':
        Get.to(() => const LaundryServicesScreen());
      case 'car_wash':
        Get.to(() => const CarWashScreen());
      case 'home_cleaning':
        Get.to(() => const HomeCleaningScreen());
      case 'pharmacy':
        Get.to(() => const PharmacyScreen());
      case 'water':
        Get.to(() => const WaterScreen());
      case 'express':
        Get.to(() => const ExpressScreen());
      case 'courier':
        Get.to(() => const CourierScreen());
      case 'local_store':
        Get.to(() => const LocalStoreScreen());
      case 'services':
        controller.selectNavigation(HomeController.navServices);
      case 'food':
        controller.selectSubcategory(0);
        Get.to(() => const CategoryScreen(categoryName: 'Food'));
      case 'all':
        // BUG-024: "All" lists every service to pick from; it used to open
        // the food category screen under an "All" title.
        Get.to(() => _buildAllServicesPage(controller));
      default:
        if (label.isEmpty) return;
        Get.to(() => CategoryScreen(categoryName: label));
    }
  }

  /// The "All" tile: every enabled service as a tile; tapping one opens it.
  Widget _buildAllServicesPage(HomeController controller) {
    return HomeBackgroundBlend(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          leading: const Padding(
            padding: EdgeInsetsDirectional.only(start: 16),
            child: AppBackButton(),
          ),
          leadingWidth: 54,
          centerTitle: true,
          title: Text(
            'core_home_vertical_all'.tr,
            style: AppFonts.outfit(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF2C2520),
            ),
          ),
        ),
        body: Obx(() {
          final tiles = _verticalTiles(
            controller,
          ).where((tile) => tile['slug'] != 'all').toList();
          return SingleChildScrollView(
            padding: const EdgeInsets.only(top: 12, bottom: 24),
            child: _categoryGrid(controller, tiles),
          );
        }),
      ),
    );
  }

  void _openSeeAll(HomeController controller, String target) {
    switch (target) {
      case 'orders':
        controller.goToOrdersTab();
      case 'grocery':
        Get.to(() => const GroceryScreen());
      case 'pharmacy':
        Get.to(() => const PharmacyScreen());
      case 'water':
        Get.to(() => const WaterScreen());
      case 'food':
        controller.selectSubcategory(0);
        Get.to(
          () => const CategoryScreen(
            categoryName: 'Food',
            showUnder30Minutes: false,
          ),
        );
      default:
        break;
    }
  }

  /// [sectionKey] is the homeHub section key (trending, recent_orders, …);
  /// section titles may come translated from the server, so match on the key.
  Widget _buildNoDataPlaceholder(String sectionKey) {
    final String message;
    switch (sectionKey) {
      case 'recent_orders':
        message = 'core_home_empty_recent_orders'.tr;
      case 'trending':
        message = 'core_home_empty_trending'.tr;
      case 'under_30_minutes':
        message = 'core_home_empty_under_30'.tr;
      case 'top_grocery':
        message = 'core_home_empty_grocery'.tr;
      case 'trusted_pharmacies':
        message = 'core_home_empty_pharmacies'.tr;
      case 'top_rated_suppliers':
        message = 'core_home_empty_suppliers'.tr;
      default:
        message = 'core_home_empty_default'.tr;
    }

    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'lib/assets/images/Nodata.png',
              width: 86,
              height: 86,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: AppFonts.outfit(
                color: const Color(0xFF7A6A60),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  /// homeHub cards carry the vendor id as `id` for every section; the
  /// grocery, pharmacy and water screens read `name`, and water `vendorId`.
  void _openStore(String sectionKey, Map<String, dynamic> item) {
    final store = {...item, 'name': item['title']};
    switch (sectionKey) {
      case 'top_grocery':
        Get.to(() => GroceryDetailsScreen(store: store));
      case 'trusted_pharmacies':
        Get.to(() => PharmacyItemsScreen(store: store));
      case 'top_rated_suppliers':
        Get.to(
          () => WaterSupplierDetailsScreen(
            supplier: {...store, 'vendorId': int.tryParse('${item['id']}')},
          ),
        );
      case 'under_30_minutes':
      case 'trending':
        // Mixed lists: food and grocery (Trending), or all four (Under 30
        // Minutes). A grocery card opened the restaurant screen, which has no
        // items for it ("No items available").
        openVendorCard(item);
      default:
        Get.to(() => RestaurantDetailsScreen(restaurant: item));
    }
  }

  Widget _vendorSection(
    HomeController controller, {
    required String sectionKey,
    required List<Map<String, dynamic>> items,
    bool under30 = false,
  }) {
    final title = controller.sectionTitle(sectionKey);
    final seeAll = controller.sectionSeeAll(sectionKey);
    if (title.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        _buildSectionHeader(
          title,
          items.isEmpty || seeAll.isEmpty
              ? null
              // Under 30 Minutes' See all is its own list (only the stores
              // under 30 min); the backend's 'food' target opened the whole
              // Food screen with every restaurant.
              : sectionKey == 'under_30_minutes'
              ? () => Get.to(
                  () => Under30MinScreen(title: 'core_category_under_30'.tr),
                )
              : () => _openSeeAll(controller, seeAll),
          showTrendingIcon: sectionKey == 'trending',
        ),
        const SizedBox(height: 14),
        if (items.isNotEmpty)
          SizedBox(
            // The image fills what the text leaves. Under 30 cards have one
            // text line less (time sits on the image), so their row is
            // 25 dp shorter to give the same image height as the others.
            height: under30 ? 215 : 240,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemBuilder: (context, index) {
                final item = items[index];
                // Open the store in its own screen (closed ones too, to see
                // the menu); a water supplier opened the restaurant screen.
                return GestureDetector(
                  onTap: () => _openStore(sectionKey, item),
                  child: under30
                      ? _buildUnder30MinCard(controller, item)
                      : _buildRestaurantCard(controller, item),
                );
              },
            ),
          )
        else
          _buildNoDataPlaceholder(sectionKey),
      ],
    );
  }

  Widget _apiBanner(HomeController controller, String section) {
    final banner = controller.bannerFor(section);
    if (banner == null) return const SizedBox.shrink();
    final title = (banner['title'] ?? '').toString();
    final subtitle = (banner['subtitle'] ?? '').toString();
    final cta = (banner['cta'] ?? '').toString();
    final image = banner['image']?.toString() ?? '';
    return GestureDetector(
      onTap: () => _openHomeVertical((banner['link'] ?? '').toString(), ''),
      child: Container(
        // Top margin only exists when a banner shows, so an empty banner slot
        // adds no extra space between the sections around it.
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        height: 140,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            colors: [Color(0xFFFF8A3D), Color(0xFFFF5216)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image.startsWith('http'))
              Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (title.isNotEmpty)
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (cta.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        cta,
                        style: AppFonts.outfit(
                          color: const Color(0xFFFF5216),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Save More Today Section
  Widget _buildSaveMoreToday() {
    return Obx(() {
      final home = Get.find<HomeController>();
      if (_homeBusy(home)) return const SizedBox.shrink();
      if (home.homeLoaded.value) {
        if (home.homePromos.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: home.homePromos.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final image = (home.homePromos[index]['image'] ?? '').toString();
              return ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: NetImage(
                  image,
                  width: double.infinity,
                  height: 150,
                  fit: BoxFit.cover,
                  showFallback: false,
                  showLoading: false,
                ),
              );
            },
          ),
        );
      }
      return const SizedBox.shrink();
    });
  }

  // Section header builder utility
  Widget _buildSectionHeader(
    String title,
    VoidCallback? onSeeAll, {
    bool showTrendingIcon = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (showTrendingIcon)
                  const Icon(
                    Icons.trending_up_rounded,
                    color: Color(0xFFFF5216),
                    size: 18,
                  ),
              ],
            ),
          ),
          if (onSeeAll != null) SeeAllButton(onTap: onSeeAll),
        ],
      ),
    );
  }

  // Trending Section
  Widget _buildTrendingSection(HomeController controller) {
    return Obx(() {
      return _vendorSection(
        controller,
        sectionKey: 'trending',
        items: controller.homeTrending.toList(),
      );
    });
  }

  // Card view builder for food/restaurants
  Widget _buildRestaurantCard(
    HomeController controller,
    Map<String, dynamic> item,
  ) {
    final isClosed = item['isClosed'] == true || item['isClosed'] == 'true';
    final isTemporarilyClosed =
        item['isTemporarilyClosed'] == true ||
        item['isTemporarilyClosed'] == 'true';
    return Container(
      width: 220,
      margin: const EdgeInsetsDirectional.only(end: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Image & Badges
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: (item['image'] ?? '').toString().startsWith('http')
                      ? NetImage(
                          (item['image'] ?? '').toString(),
                          fit: BoxFit.cover,
                        )
                      : (item['image'] ?? '').toString().isNotEmpty
                      ? Image.asset(
                          (item['image'] ?? '').toString(),
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: const Color(0xFFF3EFEA),
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            color: Colors.grey,
                          ),
                        ),
                ),
                // Star rating first, then the offer next to it
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  end: 42,
                  child: RatingOfferBadges.of(item),
                ),
                // Heart Fav Icon
                PositionedDirectional(
                  top: 8,
                  end: 8,
                  child: Obx(() {
                    final liked = controller.isLiked(
                      (item['id'] ?? '').toString(),
                    );
                    return GestureDetector(
                      onTap: () => controller.toggleLike(
                        (item['id'] ?? '').toString(),
                        item,
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          liked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: const Color(0xFFE03A3A),
                          size: 16,
                        ),
                      ),
                    );
                  }),
                ),
                if ((item['points'] ?? '').toString().trim().isNotEmpty)
                  PositionedDirectional(
                    bottom: 8,
                    start: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Image.asset(
                            "lib/assets/images/Coin.png",
                            width: 12,
                            height: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            (item['points'] ?? '').toString(),
                            style: AppFonts.outfit(
                              color: Colors.white,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (isClosed) ...[
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                  ),
                  Positioned.fill(
                    child: _buildClosedOverlay(
                      (item['opensAt'] ?? '').toString(),
                    ),
                  ),
                ] else if (isTemporarilyClosed) ...[
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                  ),
                  Positioned.fill(child: _buildTemporarilyClosedOverlay()),
                ],
              ],
            ),
          ),
          // Info Details
          ColoredBox(
            color: (isClosed || isTemporarilyClosed)
                ? const Color(0xFFC4BBB3)
                : Colors.white,
            child: Opacity(
              opacity: (isClosed || isTemporarilyClosed) ? 0.85 : 1.0,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // One line each: a long name wrapping took height
                    // from the image (which fills the rest of the card), so
                    // cards in a row had different image sizes.
                    Text(
                      (item['title'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (item['subtitle'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFF7A6A60),
                        fontSize: 10,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.timer_outlined,
                          color: Color(0xFFFF5216),
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          (item['time'] ?? '').toString(),
                          style: AppFonts.outfit(
                            color: const Color(0xFF4A453F),
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Icon(
                          Icons.location_on_outlined,
                          color: Color(0xFFFF5216),
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          (item['dist'] ?? '').toString(),
                          style: AppFonts.outfit(
                            color: const Color(0xFF4A453F),
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        // Delivery charge on the list (client, 7 Dec).
                        if ('${item['deliveryFee'] ?? ''}'.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          const Icon(
                            Icons.delivery_dining_outlined,
                            color: Color(0xFFFF5216),
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '${item['deliveryFee']}',
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.outfit(
                                color: const Color(0xFF4A453F),
                                fontSize: 9,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'core_home_closed'.tr,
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
                        'core_home_opens_at'.trParams({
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

  Widget _buildTemporarilyClosedOverlay() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFF8A00),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                      'core_home_temp_closed_line1'.tr,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  'core_home_temp_closed_line2'.tr,
                  style: AppFonts.outfit(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                  ),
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
                color: const Color(0xFFFF8A00),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentOrdersSection() {
    final controller = Get.find<HomeController>();
    return Obx(() {
      final orders = controller.homeRecentOrders.toList();
      final title = controller.sectionTitle('recent_orders');
      final seeAll = controller.sectionSeeAll('recent_orders');
      if (title.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (orders.isNotEmpty && seeAll.isNotEmpty)
                  GestureDetector(
                    onTap: () => _openSeeAll(controller, seeAll),
                    child: Row(
                      children: [
                        Text(
                          'core_home_view_orders'.tr,
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFFFF5216),
                          size: 14,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (orders.isNotEmpty)
            // 132, not 120: a two-line store name ("Car Clean Tevragh
            // Zeina") overflowed the card by 3 px (BUG-105).
            SizedBox(
              height: 132,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: orders.length,
                itemBuilder: (context, index) {
                  return FadeSlideIn(
                    child: _buildRecentOrderCard(orders[index]),
                  );
                },
              ),
            )
          else
            _buildNoDataPlaceholder('recent_orders'),
        ],
      );
    });
  }

  Widget _buildRecentOrderCard(Map order) {
    String textOf(String key) => (order[key] ?? '').toString();
    final image = textOf('image');
    // Tapping the card opens that order's Order Details page (same page as
    // My Orders > View Order Status & Details). Reorder keeps its own tap.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => openOrderDetails(
        orderId: (order['orderId'] as int?) ?? 0,
        orderCode: textOf('orderCode'),
        orderType: (order['orderType'] as int?) ?? 0,
        vendorId: (order['vendorId'] as int?) ?? 0,
        storeName: textOf('title'),
      ),
      child: Container(
        width: 250,
        margin: const EdgeInsetsDirectional.only(end: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFEAD8C9), width: 1),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5216).withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: image.startsWith('http')
                      ? NetImage(
                          image,
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                          iconSize: 20,
                        )
                      : Container(
                          width: 54,
                          height: 54,
                          color: const Color(0xFFF3EFEA),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              textOf('title'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.outfit(
                                color: const Color(0xFF2C2520),
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFAE00),
                            size: 14,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            textOf('rating'),
                            style: AppFonts.outfit(
                              color: const Color(0xFF2C2520),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: textOf('itemPrefix'),
                              style: AppFonts.outfit(
                                color: const Color(0xFF7A6A60),
                                fontSize: 10,
                              ),
                            ),
                            TextSpan(
                              text: textOf('qty'),
                              style: AppFonts.outfit(
                                color: const Color(0xFFFF5216),
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: textOf('itemSuffix'),
                              style: AppFonts.outfit(
                                color: const Color(0xFF7A6A60),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            color: Color(0xFFFF5216),
                            size: 11,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              textOf('date'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppFonts.outfit(
                                color: const Color(0xFF7A6A60),
                                fontSize: 10,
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
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    [
                      textOf('itemsCount'),
                      textOf('orderCode'),
                    ].where((part) => part.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.outfit(
                      color: const Color(0xFF7A6A60),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                // Only delivered / cancelled orders can be reordered (can_reorder).
                if (order['canReorder'] == true &&
                    isReorderableType((order['orderType'] as int?) ?? 0))
                  GestureDetector(
                    onTap: () => reorderOrder(
                      Get.context!,
                      orderId: (order['orderId'] as int?) ?? 0,
                      orderType: (order['orderType'] as int?) ?? 0,
                      vendorId: (order['vendorId'] as int?) ?? 0,
                      vendorName: textOf('title'),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFFF5216),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.refresh_rounded,
                            color: Color(0xFFFF5216),
                            size: 12,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'core_home_reorder'.tr,
                            style: AppFonts.outfit(
                              color: const Color(0xFFFF5216),
                              fontSize: 10,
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
    );
  }

  // Under 30 Minutes
  Widget _buildUnder30MinSection(HomeController controller) {
    return Obx(() {
      return _vendorSection(
        controller,
        sectionKey: 'under_30_minutes',
        items: controller.homeUnder30.toList(),
        under30: true,
      );
    });
  }

  // Custom Card for Under 30 Minutes Items
  Widget _buildUnder30MinCard(
    HomeController controller,
    Map<String, dynamic> item,
  ) {
    final isClosed = item['isClosed'] == true || item['isClosed'] == 'true';
    final isTemporarilyClosed =
        item['isTemporarilyClosed'] == true ||
        item['isTemporarilyClosed'] == 'true';
    return Container(
      width: 190,
      margin: const EdgeInsetsDirectional.only(end: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEAD8C9), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Image & Badges
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: (item['image'] ?? '').toString().startsWith('http')
                      ? NetImage(
                          (item['image'] ?? '').toString(),
                          fit: BoxFit.cover,
                        )
                      : (item['image'] ?? '').toString().isNotEmpty
                      ? Image.asset(
                          (item['image'] ?? '').toString(),
                          fit: BoxFit.cover,
                        )
                      : Container(
                          color: const Color(0xFFF3EFEA),
                          child: const Icon(
                            Icons.image_not_supported_outlined,
                            color: Colors.grey,
                          ),
                        ),
                ),
                // Rating, then the offer next to it (same as other cards)
                PositionedDirectional(
                  top: 10,
                  start: 10,
                  end: 10,
                  child: RatingOfferBadges.of(item),
                ),
                // Bottom overlays: Left Points, Right Delivery Time
                Positioned(
                  bottom: 8,
                  left: 8,
                  right: 8,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if ((item['points'] ?? '').toString().trim().isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                "lib/assets/images/Coin.png",
                                width: 12,
                                height: 12,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                (item['points'] ?? '').toString(),
                                style: AppFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Time Badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.access_time_rounded,
                              color: Colors.white,
                              size: 10,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              (item['time'] ?? '').toString(),
                              style: AppFonts.outfit(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (isClosed) ...[
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                  ),
                  Positioned.fill(
                    child: _buildClosedOverlay(
                      (item['opensAt'] ?? '').toString(),
                    ),
                  ),
                ] else if (isTemporarilyClosed) ...[
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                  ),
                  Positioned.fill(child: _buildTemporarilyClosedOverlay()),
                ],
              ],
            ),
          ),
          // Info Details
          Opacity(
            opacity: (isClosed || isTemporarilyClosed) ? 0.65 : 1.0,
            child: Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // One line each so every card's image is the same size
                  // (the image fills what the text leaves).
                  Text(
                    (item['title'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (item['subtitle'] ?? '').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.outfit(
                      color: const Color(0xFF7A6A60),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Mid-page Grocery Promo Banner (slider)
  Widget _buildGroceryPromoBanner(HomeController controller) {
    return Obx(() => _apiBanner(controller, 'grocery'));
  }

  // Top Grocery Stores
  Widget _buildTopGroceryStores(HomeController controller) {
    return Obx(() {
      return _vendorSection(
        controller,
        sectionKey: 'top_grocery',
        items: controller.homeTopGrocery.toList(),
      );
    });
  }

  // Mid-page Pharmacy Promo Banner (slider)
  Widget _buildPharmacyPromoBanner(HomeController controller) {
    return Obx(() => _apiBanner(controller, 'pharmacy'));
  }

  // Mid-page Water Promo Banner (slider)
  Widget _buildWaterPromoBanner(HomeController controller) {
    return Obx(() => _apiBanner(controller, 'water'));
  }

  // Trusted Pharmacies
  Widget _buildTrustedPharmacies(HomeController controller) {
    return Obx(() {
      return _vendorSection(
        controller,
        sectionKey: 'trusted_pharmacies',
        items: controller.homeTrusted.toList(),
      );
    });
  }

  // Top Rated Suppliers (Water)
  Widget _buildTopRatedSuppliers(HomeController controller) {
    return Obx(() {
      return _vendorSection(
        controller,
        sectionKey: 'top_rated_suppliers',
        items: controller.homeSuppliers.toList(),
      );
    });
  }

  // Bottom Navigation Bar
  Widget _buildBottomNavigationBar(HomeController controller) {
    return Obx(
      () => AppBottomNavBar(
        selectedIndex: controller.currentNavIndex.value,
        onTap: (index) {
          if (index == 0) {
            controller.selectNavigation(0);
            controller.loadHome();
            return;
          }
          // Standalone home — jump into shell at the chosen tab
          controller.selectNavigation(index);
          Get.offAll(
            () => const MainShellScreen(),
            transition: Transition.fadeIn,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        },
      ),
    );
  }
}

class _HomeTopBannerCarousel extends StatefulWidget {
  const _HomeTopBannerCarousel();

  @override
  State<_HomeTopBannerCarousel> createState() => _HomeTopBannerCarouselState();
}

class _HomeTopBannerCarouselState extends State<_HomeTopBannerCarousel> {
  final PageController _pageController = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  void _startAutoScroll() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final home = Get.find<HomeController>();
      final count = home.homeSliders.length;
      if (count <= 1) return;
      final next = (_index + 1) % count;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = Get.find<HomeController>();
    return Obx(() {
      if (home.homeLoading.value && !home.homeLoaded.value) {
        // Home data still loading: show nothing, but keep the banner's height
        // so the header and search bar do not jump when the banner arrives.
        return const SizedBox(height: 140);
      }
      if (home.homeLoaded.value) {
        final slides = home.homeSliders;
        if (slides.isEmpty) return const SizedBox.shrink();
        if (slides.length == 1) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: NetImage(
                (slides.first['image'] ?? '').toString(),
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                showFallback: false,
                showLoading: false,
              ),
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 140,
              child: PageView.builder(
                controller: _pageController,
                itemCount: slides.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, index) {
                  final image = (slides[index]['image'] ?? '').toString();
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: image.startsWith('http')
                          ? NetImage(
                              image,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              showFallback: false,
                              showLoading: false,
                            )
                          : const SizedBox(height: 140),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            // Page dots: the current one is a longer orange pill.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < slides.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: i == _index ? 22 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _index
                          ? const Color(0xFFFF5216)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ],
        );
      }
      return const SizedBox.shrink();
    });
  }
}

class _HomeAvatar extends StatelessWidget {
  const _HomeAvatar();

  @override
  Widget build(BuildContext context) {
    final home = Get.find<HomeController>();
    // The avatar opens the Account tab. A tab switch, not a pushed screen, so
    // repeated taps cannot stack copies of the page (guests get the login
    // sheet from selectNavigation).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => home.selectNavigation(HomeController.navProfile),
      child: Obx(() {
        final imageUrl = ApiConstants.mediaUrl(home.profileImage.value);
        if (imageUrl == null) return const _HomePersonIcon();
        return ClipOval(
          child: Image.network(
            imageUrl,
            width: 36,
            height: 36,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const _HomePersonIcon(),
          ),
        );
      }),
    );
  }
}

class _HomePersonIcon extends StatelessWidget {
  const _HomePersonIcon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: const Color(0xFFFF5216), width: 1.5),
      ),
      child: const Icon(
        Icons.person_rounded,
        color: Color(0xFFFF5216),
        size: 22,
      ),
    );
  }
}
