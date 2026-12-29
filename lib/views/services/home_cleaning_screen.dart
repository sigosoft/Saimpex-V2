import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../controllers/home_controller.dart';
import '../../controllers/select_location_controller.dart';
import '../../navigation/bottom_nav_router.dart';
import '../../widgets/app_bottom_nav_bar.dart';
import '../../widgets/see_all_button.dart';
import '../select_location_screen.dart';
import '../../models/service_repository.dart';
import 'home_cleaning_provider_detail_screen.dart';
import 'service_provider_list.dart';
import 'service_banner_image.dart';
import '../../utils/api_language.dart';

import '../../utils/app_fonts.dart';
import '../../widgets/status_dot.dart';
import '../widgets/search_mic_button.dart';
import '../widgets/search_camera_button.dart';

class HomeCleaningScreen extends StatelessWidget {
  const HomeCleaningScreen({super.key});

  /// The bundled picture that fits a service type name (from the design);
  /// null shows the cleaning icon.
  static String? _categoryImage(String nameEn) {
    final name = nameEn.toLowerCase();
    if (name.contains('deep')) return 'lib/assets/images/Deep Cleaning.png';
    if (name.contains('kitchen')) {
      return 'lib/assets/images/Kitchen Cleaning.png';
    }
    if (name.contains('bed')) return 'lib/assets/images/bedroom_cleaning.png';
    if (name.contains('sofa') || name.contains('upholster')) {
      return 'lib/assets/images/Sofa Cleaning.png';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF6F0),
        body: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(bottom: 120 + bottomInset),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBannerSection(),
                    const SizedBox(height: 36),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildPageTitle(),
                          const SizedBox(height: 22),
                          _buildExploreCategories(),
                          _buildSearchBar(),
                          const SizedBox(height: 22),
                          _buildNearbySection(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AppBottomNavBar(
                selectedIndex: HomeController.navServices,
                onTap: BottomNavRouter.go,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBannerSection() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const ServiceBannerImage(
          vertical: ServiceRepository.homeCleaning,
          asset: 'lib/assets/images/Home_cleaning_banner.png',
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: -30,
          child: _buildLocationCard(),
        ),
      ],
    );
  }

  Widget _buildLocationCard() {
    return GestureDetector(
      onTap: pickDeliveryLocation,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFFF2E6DC)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0E6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.location_on_outlined,
                color: Color(0xFFFF5216),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'svc_current_location'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFF9A8E86),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Follows the address when it is changed here.
                  Obx(
                    () => Text(
                      SelectLocationController.selectedTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Color(0xFF2C2520),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPageTitle() {
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Title + small orange star as superscript on "Cleaning"
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(
                  'svc_home_cleaning'.tr,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: const Color(0xFF1A202C),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ),
              const PositionedDirectional(
                top: -1,
                end: -2,
                child: Icon(
                  Icons.star_rounded,
                  color: Color(0xFFFF8A65),
                  size: 11,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Soft peach line under title — full width, fades at both edges
          SizedBox(
            width: double.infinity,
            height: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFFA07A).withValues(alpha: 0),
                    const Color(0xFFFFA07A),
                    const Color(0xFFFFA07A).withValues(alpha: 0),
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'svc_home_cleaning_subtitle'.tr,
            textAlign: TextAlign.center,
            style: AppFonts.outfit(
              color: const Color(0xFF718096),
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  /// Home cleaning's service types from Admin (`customer/serviceHome` →
  /// `service_types`), in the app language. It was a fixed list (Deep,
  /// Kitchen, Bedroom, Sofa) whatever Admin set; nothing shows without types.
  Widget _buildExploreCategories() {
    if (!Get.isRegistered<ServiceRepository>()) return const SizedBox.shrink();
    return FutureBuilder<ServiceHome>(
      future: Get.find<ServiceRepository>().fetchServiceHome(
        vertical: ServiceRepository.homeCleaning,
        language: apiLanguageCode(),
      ),
      builder: (context, snapshot) {
        final types = (snapshot.data?.types ?? const []).take(4).toList();
        if (types.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: _exploreCategoriesCard([
            for (final type in types)
              {'label': type.name, 'image': _categoryImage(type.nameEn) ?? ''},
          ]),
        );
      },
    );
  }

  Widget _exploreCategoriesCard(List<Map<String, String>> categories) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // "See All" removed: it had no action.
          Text(
            'svc_explore_categories'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2C2520),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < categories.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: _buildCategoryItem(categories[i])),
              ],
              // Keep four equal columns when Admin has fewer types.
              for (var i = categories.length; i < 4; i++) ...[
                const SizedBox(width: 8),
                const Expanded(child: SizedBox.shrink()),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryItem(Map<String, String> cat) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Image.asset(
            cat['image']!,
            width: 66,
            height: 66,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 66,
              height: 66,
              color: const Color(0xFFFFF3EB),
              alignment: Alignment.center,
              child: const Icon(
                Icons.cleaning_services_rounded,
                color: Color(0xFFFF5216),
                size: 26,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          cat['label']!,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() => ScanSearchHost(builder: _searchBarFor);

  Widget _searchBarFor(TextEditingController controller) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 8, 0),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: Color(0xFF9A8E86), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: SearchMicButton.openGlobalSearch,
              style: AppFonts.outfit(color: Colors.black, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'svc_search_cleaning_hint'.tr,
                hintStyle: AppFonts.outfit(
                  color: const Color(0xFF9A8E86),
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          SearchMicButton(
            controller: controller,
            onSearch: SearchMicButton.openGlobalSearch,
            size: 36,
            iconSize: 18,
            idleColor: const Color(0xFFFFF0E6),
          ),
        ],
      ),
    );
  }

  Widget _buildNearbySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'svc_cleaning_near_you'.tr,
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SeeAllButton(),
          ],
        ),
        const SizedBox(height: 12),
        ServiceProviderList(
          vertical: ServiceRepository.homeCleaning,
          cardBuilder: _buildServiceCard,
        ),
      ],
    );
  }

  Widget _providerImageFallback() {
    return Container(
      color: const Color(0xFFFFF3EB),
      alignment: Alignment.center,
      child: Image.asset(
        'lib/assets/images/Home_cleaning.png',
        height: 80,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildServiceCard(Map<String, String> item) {
    return GestureDetector(
      onTap: () =>
          Get.to(() => HomeCleaningProviderDetailScreen(provider: item)),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 150,
                  width: double.infinity,
                  child: item['image']!.startsWith('http')
                      ? Image.network(
                          item['image']!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _providerImageFallback(),
                        )
                      : Image.asset(
                          item['image']!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _providerImageFallback(),
                        ),
                ),
                PositionedDirectional(
                  start: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusDot(open: item['points'] == 'core_open'.tr),
                        const SizedBox(width: 4),
                        Text(
                          item['points']!,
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
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item['name']!,
                          style: AppFonts.outfit(
                            color: const Color(0xFF2C2520),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Color(0xFFFFB800),
                            size: 16,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            item['rating']!,
                            style: AppFonts.outfit(
                              color: const Color(0xFF2C2520),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFFFF5216),
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        item['distance']!,
                        style: AppFonts.outfit(
                          color: const Color(0xFF7A6A60),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          // No price from the server: no "Starting from" line.
                          children: (item['price'] ?? '').trim().isEmpty
                              ? const []
                              : [
                                  Text(
                                    'svc_starting_from'.tr,
                                    style: AppFonts.outfit(
                                      color: const Color(0xFF9A8E86),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  RichText(
                                    text: TextSpan(
                                      style: AppFonts.outfit(
                                        color: const Color(0xFFFF5216),
                                        fontWeight: FontWeight.w800,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: item['price'],
                                          style: const TextStyle(fontSize: 20),
                                        ),
                                        TextSpan(
                                          text: 'svc_mru_suffix'.tr,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Get.to(
                          () =>
                              HomeCleaningProviderDetailScreen(provider: item),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5216),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFFF5216,
                                ).withValues(alpha: 0.25),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Text(
                            'svc_view_services'.tr,
                            style: AppFonts.outfit(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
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
      ),
    );
  }
}
