import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../chat_screen.dart';
import '../../models/service_repository.dart';
import 'car_wash_service_location_screen.dart';
import 'provider_services_mixin.dart';
import '../../widgets/app_back_button.dart';

import '../../utils/app_fonts.dart';
import '../../utils/toast_helper.dart';
class CarWashProviderDetailScreen extends StatefulWidget {
  final Map<String, String> provider;

  const CarWashProviderDetailScreen({super.key, required this.provider});

  @override
  State<CarWashProviderDetailScreen> createState() =>
      _CarWashProviderDetailScreenState();
}

class _CarWashProviderDetailScreenState
    extends State<CarWashProviderDetailScreen>
    with ProviderServicesMixin<CarWashProviderDetailScreen> {
  int _selectedTab = 0;
  int _reviewFilter = 0;

  @override
  String get serviceVertical => ServiceRepository.carWash;

  @override
  Map<String, String> get providerCard => widget.provider;

  @override
  void initState() {
    super.initState();
    loadProviderServices();
    loadProviderReviews();
  }

  // Translation keys.
  static const _tabs = ['svc_tab_services', 'svc_tab_reviews', 'svc_tab_about'];
  static const _reviewFilters = [
    'svc_filter_all_reviews',
    'svc_filter_most_recent',
    'svc_filter_highest_rated',
  ];

  String get _name => widget.provider['name'] ?? '';
  String get _rating => widget.provider['rating'] ?? '';
  String get _distance => widget.provider['distance'] ?? '';
  String get _banner => widget.provider['image'] ?? '';

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.viewPaddingOf(context).top;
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
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.only(bottom: 24 + bottomInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(topInset),
              const SizedBox(height: 14),
              _buildTabs(),
              if (_selectedTab == 0) _buildServicesList(),
              if (_selectedTab == 1) _buildReviewsTab(),
              if (_selectedTab == 2) _buildAbout(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(double topInset) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: 210,
          width: double.infinity,
          child: _buildBannerImage(),
        ),
        PositionedDirectional(
          top: topInset + 8,
          start: 16,
          child: AppBackButton(onTap: () => Get.back()),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 105, 16, 0),
          child: _buildInfoCard(),
        ),
      ],
    );
  }

  Widget _buildBannerImage() {
    final isAsset = _banner.startsWith('lib/');
    if (isAsset) {
      return Image.asset(
        _banner,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 210,
        errorBuilder: (_, _, _) => Container(
          color: const Color(0xFFFFE8DC),
          alignment: Alignment.center,
          child: Image.asset('lib/assets/images/car_wash.png', height: 80),
        ),
      );
    }
    return Image.network(
      _banner,
      fit: BoxFit.cover,
      width: double.infinity,
      height: 210,
      errorBuilder: (_, _, _) => Container(
        color: const Color(0xFFFFE8DC),
        alignment: Alignment.center,
        child: Image.asset('lib/assets/images/car_wash.png', height: 80),
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            _name,
            textAlign: TextAlign.center,
            style: AppFonts.outfit(
              color: const Color(0xFF1B2B4A),
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$_rating ',
                style: AppFonts.outfit(
                  color: const Color(0xFF1B2B4A),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'svc_reviews_count_paren'.trParams({'count': '$reviewTotal'}),
                style: AppFonts.outfit(
                  color: const Color(0xFF9A8E86),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.location_on_rounded,
                color: Color(0xFFFF5216),
                size: 15,
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  _distance,
                  style: AppFonts.outfit(
                    color: const Color(0xFF7A6A60),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.access_time_rounded,
                color: Color(0xFF1A6BB5),
                size: 15,
              ),
              const SizedBox(width: 5),
              Text(
                'svc_open_until'.trParams({'time': '6:00 PM'}),
                style: AppFonts.outfit(
                  color: const Color(0xFF1A6BB5),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _buildDirectionsButton()),
              const SizedBox(width: 10),
              Expanded(child: _buildChatButton()),
            ],
          ),
        ],
      ),
    );
  }

  /// Google Maps directions from the customer's position to the provider
  /// (the button did nothing before, 4 Dec).
  Future<void> _openDirections() async {
    final lat = double.tryParse(widget.provider['latitude'] ?? '');
    final lng = double.tryParse(widget.provider['longitude'] ?? '');
    if (lat == null || lng == null || (lat == 0 && lng == 0)) {
      showAppToast('svc_directions_unavailable'.tr);
      return;
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$lat,$lng',
      'travelmode': 'driving',
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        showAppToast('svc_directions_unavailable'.tr);
      }
    } catch (_) {
      showAppToast('svc_directions_unavailable'.tr);
    }
  }

  Widget _buildDirectionsButton() {
    return GestureDetector(
      onTap: _openDirections,
      child: Container(
      height: 46,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFFF5216), width: 1.4),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.location_on_outlined,
            color: Color(0xFFFF5216),
            size: 18,
          ),
          const SizedBox(width: 6),
          Text(
            'svc_get_directions'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildChatButton() {
    return GestureDetector(
      onTap: () => Get.to(
        () => ChatScreen(
          // The vendor's id: without it the message reached no vendor while
          // showing as sent here (HS-24).
          restaurant: {
            'vendor_id': providerCard['id'] ?? '',
            'name': _name,
            'title': _name,
            'image': _banner,
          },
        ),
      ),
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: const LinearGradient(
            colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF5216).withValues(alpha: 0.28),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.chat_bubble_outline_rounded,
              color: Colors.white,
              size: 17,
            ),
            const SizedBox(width: 6),
            Text(
              'svc_chat'.tr,
              style: AppFonts.outfit(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabs() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _selectedTab = i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            _tabs[i].tr,
                            textAlign: TextAlign.center,
                            style: AppFonts.outfit(
                              color: _selectedTab == i
                                  ? const Color(0xFFFF5216)
                                  : const Color(0xFF9A8E86),
                              fontSize: 14,
                              fontWeight: _selectedTab == i
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height: 2.5,
                          width: _selectedTab == i ? 64 : 0,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5216),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: Color(0xFFEDE4DA)),
      ],
    );
  }

  Widget _buildServicesList() => buildProviderServices(_buildServiceItem);

  Widget _buildServiceItem(Map<String, String> item) {
    void openConfigure() {
      selectService(item);
      Get.to(
        () => CarWashServiceLocationScreen(service: item, providerName: _name),
      );
    }

    return GestureDetector(
      onTap: openConfigure,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    item['image']!,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 72,
                      height: 72,
                      color: const Color(0xFFFFF3EB),
                      alignment: Alignment.center,
                      child: Image.asset(
                        'lib/assets/images/car_wash.png',
                        width: 36,
                        height: 36,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title']!,
                        style: AppFonts.outfit(
                          color: const Color(0xFF1A1A1A),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item['description']!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.outfit(
                          color: const Color(0xFF8A7E76),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'svc_starting_from'.tr,
                        style: AppFonts.outfit(
                          color: const Color(0xFF9A8E86),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['price']!,
                        style: AppFonts.outfit(
                          color: const Color(0xFFFF5216),
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: openConfigure,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFF5216,
                          ).withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      'svc_add_upper'.tr,
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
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

  Widget _buildReviewsTab() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRatingSummaryCard(),
          const SizedBox(height: 14),
          _buildReviewFilters(),
          const SizedBox(height: 14),
          for (var i = 0; i < providerReviews.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _buildReviewCard(providerReviews[i]),
          ],
          if (providerReviews.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: reviewsLoading
                    ? const CircularProgressIndicator(color: Color(0xFFFF5216))
                    : Text(
                        'core_no_reviews_yet'.tr,
                        style: AppFonts.outfit(
                          color: const Color(0xFFA59A94),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRatingSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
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
          Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF00B25C),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Colors.white,
                      size: 12,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      reviewAverage.toStringAsFixed(1),
                      style: AppFonts.outfit(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: List.generate(5, (index) {
                  return Icon(
                    reviewAverage >= index + 1
                        ? Icons.star_rounded
                        : reviewAverage > index
                        ? Icons.star_half_rounded
                        : Icons.star_border_rounded,
                    color: const Color(0xFFFFAE00),
                    size: 15,
                  );
                }),
              ),
              const SizedBox(height: 6),
              Text(
                'svc_reviews_count'.trParams({'count': '$reviewTotal'}),
                style: AppFonts.outfit(
                  color: const Color(0xFF9A8E86),
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Container(width: 1, height: 100, color: const Color(0xFFEDE6DF)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              children: [
                for (var i = 0; i < reviewBreakdown.length; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  _buildBreakdownRow(
                    reviewBreakdown[i]['star'] as String,
                    reviewBreakdown[i]['pct'] as double,
                    reviewBreakdown[i]['count'] as String,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String star, double pct, String count) {
    return Row(
      children: [
        Text(
          star,
          style: AppFonts.outfit(
            color: const Color(0xFF1B2B4A),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 5,
              child: Stack(
                children: [
                  Container(color: const Color(0xFFFFE8DC)),
                  FractionallySizedBox(
                    widthFactor: pct.clamp(0.0, 1.0),
                    child: Container(color: const Color(0xFFFF5216)),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 36,
          child: Text(
            count,
            textAlign: TextAlign.end,
            style: AppFonts.outfit(
              color: const Color(0xFF9A8E86),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReviewFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (var i = 0; i < _reviewFilters.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            GestureDetector(
              onTap: () {
                setState(() => _reviewFilter = i);
                loadProviderReviews(i);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: _reviewFilter == i
                      ? const Color(0xFFFF5216)
                      : const Color(0xFFFFEDE6),
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Text(
                  _reviewFilters[i].tr,
                  style: AppFonts.outfit(
                    color: _reviewFilter == i
                        ? Colors.white
                        : const Color(0xFF5C5651),
                    fontSize: 13,
                    fontWeight: _reviewFilter == i
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> review) {
    final rating = review['rating'] as int;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipOval(
                child: Image.network(
                  review['avatar'] as String,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 40,
                    height: 40,
                    color: const Color(0xFFFFF3EB),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Color(0xFFFF5216),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review['name'] as String,
                      style: AppFonts.outfit(
                        color: const Color(0xFF1B2B4A),
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (review['time'] as String).tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF9A8E86),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: i < rating
                        ? const Color(0xFFFF5216)
                        : const Color(0xFFE0D6CC),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            review['text'] as String,
            style: AppFonts.outfit(
              color: const Color(0xFF7A6A60),
              fontSize: 12.5,
              height: 1.45,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAbout() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Text(
          'svc_about_car_wash'.trParams({'name': _name}),
          style: AppFonts.outfit(
            color: const Color(0xFF7A6A60),
            fontSize: 13.5,
            height: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
