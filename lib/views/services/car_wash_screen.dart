import 'dart:ui';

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
import 'car_wash_provider_detail_screen.dart';
import 'service_provider_list.dart';

import '../../utils/app_fonts.dart';

class CarWashScreen extends StatelessWidget {
  const CarWashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF6F0),
        body: _ScrollScrim(
          builder: (context, controller, scrolled) => Stack(
            children: [
              Positioned.fill(
                child: SingleChildScrollView(
                  controller: controller,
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
                            const SizedBox(height: 16),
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
              // Once the page scrolls, a band the height of the status bar keeps
              // the content from showing through behind the clock and icons.
              if (scrolled)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: MediaQuery.viewPaddingOf(context).top,
                  child: const ColoredBox(color: Color(0xFFFAF6F0)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBannerSection() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 0.72,
            child: Image.asset(
              'lib/assets/images/carwash_banner.png',
              width: double.infinity,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) =>
                  Container(height: 240, color: const Color(0xFFFF5216)),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: -28,
          child: _buildLocationCard(),
        ),
      ],
    );
  }

  Widget _buildLocationCard() {
    return GestureDetector(
      onTap: () => Get.to(() => const SelectLocationScreen()),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.55),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5216).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      color: Color(0xFFFF5216),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'svc_current_location'.tr,
                          style: AppFonts.outfit(
                            color: const Color(0xFF9A8E86),
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          SelectLocationController.selectedTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.outfit(
                            color: const Color(0xFF2C2520),
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: Color(0xFF5A5048),
                    size: 26,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageTitle() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildFadeLine(opaqueAtStart: true)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'svc_car_wash'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFF1B2B4A),
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Expanded(child: _buildFadeLine(opaqueAtStart: false)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'svc_car_wash_subtitle'.tr,
          textAlign: TextAlign.center,
          style: AppFonts.outfit(
            color: const Color(0xFF7A6A60),
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
        ),
      ],
    );
  }

  Widget _buildFadeLine({required bool opaqueAtStart}) {
    const lineColor = Color(0xFFFF8A5C);
    return Container(
      height: 1.2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: opaqueAtStart
              ? [lineColor, lineColor.withValues(alpha: 0)]
              : [lineColor.withValues(alpha: 0), lineColor],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: Color(0xFFA59A94), size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              style: AppFonts.outfit(color: Colors.black, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'svc_search_car_wash_hint'.tr,
                hintStyle: AppFonts.outfit(
                  color: const Color(0xFFA59A94),
                  fontSize: 12.5,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFFFF1E6),
            ),
            alignment: Alignment.center,
            child: Image.asset(
              'lib/assets/images/Voice.png',
              width: 15,
              height: 15,
              color: const Color(0xFFFF5216),
              errorBuilder: (_, _, _) => const Icon(
                Icons.mic_rounded,
                color: Color(0xFFFF5216),
                size: 16,
              ),
            ),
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
            Expanded(
              child: Text(
                'svc_car_wash_near_you'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFF2C2520),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SeeAllButton(),
          ],
        ),
        const SizedBox(height: 12),
        ServiceProviderList(
          vertical: ServiceRepository.carWash,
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
        'lib/assets/images/car_wash.png',
        height: 80,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildServiceCard(Map<String, String> item) {
    return GestureDetector(
      onTap: () => Get.to(() => CarWashProviderDetailScreen(provider: item)),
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
                        Image.asset(
                          'lib/assets/images/Coin.png',
                          width: 12,
                          height: 12,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.monetization_on,
                            color: Color(0xFFFFAE00),
                            size: 12,
                          ),
                        ),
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
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF6E8),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFFFB800),
                              size: 14,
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
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: Color(0xFFF2E6DC),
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
                          () => CarWashProviderDetailScreen(provider: item),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5216),
                            borderRadius: BorderRadius.circular(30),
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

/// Gives [builder] a scroll controller and whether the page has scrolled.
class _ScrollScrim extends StatefulWidget {
  const _ScrollScrim({required this.builder});

  final Widget Function(
    BuildContext context,
    ScrollController controller,
    bool scrolled,
  )
  builder;

  @override
  State<_ScrollScrim> createState() => _ScrollScrimState();
}

class _ScrollScrimState extends State<_ScrollScrim> {
  final _controller = ScrollController();
  bool _scrolled = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final scrolled = _controller.hasClients && _controller.offset > 8;
      if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _controller, _scrolled);
}
