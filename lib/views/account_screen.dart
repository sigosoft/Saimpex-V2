import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/colors.dart';
import '../constants/text_styles.dart';
import '../controllers/home_controller.dart';
import '../core/network/api_exception.dart';
import '../core/push/push_notifications.dart';
import '../core/update/app_update.dart';
import '../core/storage/session_store.dart';
import '../models/auth_repository.dart';
import '../models/profile_repository.dart';
import '../utils/api_language.dart';
import '../utils/toast_helper.dart';
import '../widgets/profile_image_view.dart';
import 'my_favourites_screen.dart';
import 'my_orders_screen.dart';
import 'rewards_referral_screen.dart';
import 'saved_addresses_screen.dart';
import 'my_subscriptions_screen.dart';
import 'my_schedules_screen.dart';
import 'pay_later_screen.dart';
import 'wallet_screen.dart';
import 'app_preferences_screen.dart';
import 'help_support_screen.dart';
import 'support_messages_screen.dart';
import '../models/support_repository.dart';
import 'terms_conditions_screen.dart';
import 'login_screen.dart';
import 'edit_profile_screen.dart';
import 'widgets/language_selector.dart';
import '../widgets/app_back_button.dart';
import '../widgets/home_background_blend.dart';
import '../widgets/app_bottom_nav_bar.dart';
import '../widgets/animated_coin.dart';
import '../navigation/bottom_nav_router.dart';

import '../utils/app_fonts.dart';
import '../widgets/button_spinner.dart';

class AccountScreen extends StatefulWidget {
  final bool showBottomNav;

  const AccountScreen({super.key, this.showBottomNav = true});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _showDeleteMenu = false;
  String _walletAmount = '0';
  String _rewardPoints = '0';
  int _supportUnread = 0;
  Worker? _navWorker;
  Worker? _sessionWorker;

  @override
  void initState() {
    super.initState();
    _loadAccountData();
    if (Get.isRegistered<HomeController>()) {
      _navWorker = ever<int>(Get.find<HomeController>().currentNavIndex, (
        index,
      ) {
        if (index == HomeController.navProfile) {
          _loadAccountData();
        }
      });
    }
    if (Get.isRegistered<SessionStore>()) {
      _sessionWorker = ever(Get.find<SessionStore>().profileRevision, (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _navWorker?.dispose();
    _sessionWorker?.dispose();
    super.dispose();
  }

  void _loadAccountData() {
    _fetchProfile();
    _fetchUserPoints();
    _fetchSupportUnread();
  }

  /// Unread messages from SAIMPEX support (API §6.37); 0 for guests.
  Future<void> _fetchSupportUnread() async {
    if (!Get.isRegistered<SessionStore>()) return;
    final token = Get.find<SessionStore>().token;
    if (token == null || token.isEmpty) return;
    try {
      final result = await SupportRepository.instance.threads(
        apiLanguageCode(),
      );
      if (mounted) setState(() => _supportUnread = result.unread);
    } catch (_) {}
  }

  Future<void> _fetchProfile() async {
    if (!Get.isRegistered<SessionStore>() ||
        !Get.isRegistered<ProfileRepository>()) {
      return;
    }
    final session = Get.find<SessionStore>();
    final token = session.token;
    if (token == null || token.isEmpty) return;

    try {
      final profile = await Get.find<ProfileRepository>().fetchProfile(
        apiLanguageCode(),
      );
      final currentToken = session.token;
      if (!mounted || currentToken == null || currentToken.isEmpty) return;
      await session.saveSession(
        token: currentToken,
        user: profile.mergedWith(session.readUser()),
      );
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _fetchUserPoints() async {
    if (!Get.isRegistered<SessionStore>() ||
        !Get.isRegistered<ProfileRepository>()) {
      return;
    }
    final session = Get.find<SessionStore>();
    final token = session.token;
    if (token == null || token.isEmpty) return;

    try {
      final pointsData = await Get.find<ProfileRepository>().fetchUserPoints(
        apiLanguageCode(),
      );
      if (!mounted) return;
      setState(() {
        // WALLET is the SAIMPEX Wallet balance (spendable at any store), not
        // loyalty points, which are store-specific and shown separately.
        final wallet = Get.isRegistered<HomeController>()
            ? Get.find<HomeController>().walletBalance.value.trim()
            : '';
        _walletAmount = wallet.isEmpty ? '0' : wallet;
        _rewardPoints = _formatNumber(pointsData.userPoints);
      });
    } catch (_) {}
  }

  String _formatNumber(num value) {
    if (value % 1 == 0) {
      final intVal = value.toInt();
      final str = intVal.abs().toString();
      final buffer = StringBuffer();
      for (int i = 0; i < str.length; i++) {
        if (i > 0 && (str.length - i) % 3 == 0) {
          buffer.write(',');
        }
        buffer.write(str[i]);
      }
      return (value < 0 ? '-' : '') + buffer.toString();
    }
    return value.toString();
  }

  void _openDeleteConfirmSheet() {
    setState(() => _showDeleteMenu = false);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // A drag ignores PopScope: it would close the sheet during the request.
      enableDrag: false,
      builder: (context) => const _DeleteAccountSheet(),
    );
  }

  void _openLogoutConfirmSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => const _LogoutSheet(),
    );
  }

  String _accountName() {
    final name = Get.find<SessionStore>().readUser()?.name.trim() ?? '';
    return name.isEmpty ? 'core_account_guest_name'.tr : name;
  }

  String _accountPhone() {
    final user = Get.find<SessionStore>().readUser();
    if (user == null || user.mobile.trim().isEmpty) return '';
    final code = user.countryCode?.trim() ?? '';
    // Isolated left to right so Arabic shows "+222 95200003", not "95200003 222+".
    if (code.isEmpty) return '\u2066${user.mobile}\u2069';
    return '\u2066$code ${user.mobile}\u2069';
  }

  Widget _buildAccountAvatar() {
    return ProfileImageView(
      size: 62,
      placeholder: Container(
        width: 62,
        height: 62,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFFFE8DC),
        ),
        child: const Icon(
          Icons.person_rounded,
          color: Color(0xFFFF5216),
          size: 34,
        ),
      ),
    );
  }

  /// Profile → "Check for update": opens the Update screen when a newer
  /// version is set in Admin, otherwise says so.
  Future<void> _checkForUpdate() async {
    final result = await AppUpdate.checkManually();
    if (result == true) return;
    if (result == false) {
      ToastHelper.show('core_account_up_to_date'.tr);
    } else {
      ToastHelper.showError('core_account_update_failed'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFFF5216),
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Color(0xFFFAF6F0),
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: HomeBackgroundBlend(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              Column(
                children: [
                  _buildHeader(context),
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      // Bottom space keeps the version line clear of the floating nav bar.
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 180),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'core_account_quick_actions'.tr,
                            style: AppTextStyles.title(),
                          ),
                          _buildQuickActions(),
                          const SizedBox(height: 24),
                          Text(
                            'core_account_settings'.tr,
                            style: AppTextStyles.title(),
                          ),
                          const SizedBox(height: 12),
                          _buildSettingsCard(context),
                          const SizedBox(height: 28),
                          _buildSocialRow(),
                          const SizedBox(height: 16),
                          // Figma: version, then "Check for update" under it.
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // The installed version; it said a fixed
                                // "V2.8.2" (CA-46).
                                FutureBuilder<PackageInfo>(
                                  future: PackageInfo.fromPlatform(),
                                  builder: (context, snapshot) => Text(
                                    snapshot.hasData
                                        ? 'V${snapshot.data!.version}'
                                        : '',
                                    style: AppFonts.outfit(
                                      color: const Color(0xFFA59A94),
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  onTap: _checkForUpdate,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 10,
                                    ),
                                    child: Text(
                                      'core_account_check_update'.tr,
                                      style: AppFonts.outfit(
                                        color: const Color(0xFFFF5216),
                                        fontSize: 12,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.showBottomNav)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AppBottomNavBar(
                    selectedIndex: HomeController.navProfile,
                    onTap: BottomNavRouter.go,
                  ),
                ),
              if (_showDeleteMenu) ...[
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => setState(() => _showDeleteMenu = false),
                    behavior: HitTestBehavior.translucent,
                    child: const SizedBox.expand(),
                  ),
                ),
                PositionedDirectional(
                  top: MediaQuery.of(context).padding.top + 52,
                  end: 16,
                  child: _buildDeleteMenuPopup(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeleteMenuPopup() {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: GestureDetector(
          onTap: _openDeleteConfirmSheet,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFFF5216),
                size: 20,
              ),
              const SizedBox(width: 10),
              Text(
                'core_account_delete_account'.tr,
                style: AppFonts.outfit(
                  color: const Color(0xFFFF5216),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFFFF5216),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 16,
        right: 16,
        bottom: 22,
      ),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(35),
          bottomRight: Radius.circular(35),
        ),
        gradient: LinearGradient(
          colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Back is always shown, as in Figma (CAD 023). As a Main Shell
              // tab it goes back to the Home tab.
              AppBackButton(
                onTap: () {
                  if (!widget.showBottomNav) {
                    Get.find<HomeController>().selectNavigation(
                      HomeController.navHome,
                    );
                  } else if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    BottomNavRouter.returnToShell(
                      tabIndex: HomeController.navHome,
                    );
                  }
                },
              ),
              Expanded(
                child: Text(
                  'core_account_title'.tr,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.heading(color: Colors.white),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _showDeleteMenu = !_showDeleteMenu),
                child: const SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(
                    Icons.more_vert_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              _buildAccountAvatar(),
              const SizedBox(width: 14),
              Expanded(
                child: Obx(() {
                  Get.find<SessionStore>().profileRevision.value;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _accountName(),
                        style: AppTextStyles.title(color: Colors.white),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _accountPhone(),
                        style: AppTextStyles.subtitle(
                          color: Colors.white.withValues(alpha: 0.95),
                        ),
                      ),
                    ],
                  );
                }),
              ),
              GestureDetector(
                onTap: () async {
                  await Get.to(() => const EditProfileScreen());
                  if (mounted) {
                    _loadAccountData();
                    setState(() {});
                  }
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF5216),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.edit_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: Colors.white.withValues(alpha: 0.35)),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  iconAsset: 'lib/assets/images/wallet_profile.png',
                  label: 'core_account_wallet'.tr,
                  value: _walletAmount,
                  unit: 'core_account_mru'.tr,
                  animateIcon: true,
                  onTap: () async {
                    await Get.to(() => const WalletScreen());
                    if (mounted) _fetchUserPoints();
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _buildStatCard(
                  iconAsset: 'lib/assets/images/Coin.png',
                  label: 'core_account_reward_points'.tr,
                  value: _rewardPoints,
                  animateIcon: true,
                  onTap: () async {
                    await Get.to(() => const RewardsReferralScreen());
                    if (mounted) _fetchUserPoints();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String iconAsset,
    required String label,
    required String value,
    String? unit,
    VoidCallback? onTap,
    bool animateIcon = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 124,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -22,
              bottom: -26,
              child: Opacity(
                opacity: 0.50,
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Color(0xFFFF9A5A),
                    BlendMode.srcIn,
                  ),
                  child: Image.asset(
                    'lib/assets/images/Ellipse.png',
                    width: 100,
                    height: 100,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (animateIcon)
                    iconAsset.contains('wallet')
                        ? Image.asset(
                            iconAsset,
                            width: 28,
                            height: 28,
                            fit: BoxFit.contain,
                          )
                        : AnimatedCoin(size: 28, asset: iconAsset)
                  else
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF0E6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Image.asset(
                        iconAsset,
                        width: 17,
                        height: 17,
                        fit: BoxFit.contain,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    label,
                    style: AppFonts.outfit(
                      color: const Color(0xFFA59A94),
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        value,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          height: 1,
                        ),
                      ),
                      if (unit != null) ...[
                        const SizedBox(width: 5),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            unit,
                            style: AppFonts.outfit(
                              color: const Color(0xFFA59A94),
                              fontSize: 12,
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
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      {
        'label': 'Orders',
        'text': 'core_account_orders'.tr,
        'icon': Icons.assignment_outlined,
        'bg': const Color(0xFFF1E9FF),
        'fg': const Color(0xFF8B5CF6),
      },
      {
        'label': 'My Favourite',
        'text': 'core_account_my_favourite'.tr,
        'icon': Icons.favorite_border_rounded,
        'bg': const Color(0xFFFFE8EC),
        'fg': const Color(0xFFEF4444),
      },
      {
        'label': 'My Schedules',
        'text': 'core_account_my_schedules'.tr,
        'icon': Icons.calendar_today_outlined,
        'bg': const Color(0xFFE8F1FF),
        'fg': const Color(0xFF3B82F6),
      },
      {
        'label': 'Reward & Referral',
        'text': 'core_account_reward_referral'.tr,
        'asset': 'lib/assets/images/reward.png',
        'bg': const Color(0xFFFFF0E6),
      },
      {
        'label': 'Saved Addresses',
        'text': 'core_account_saved_addresses'.tr,
        'icon': Icons.location_on_outlined,
        'bg': const Color(0xFFFFF6E0),
        'fg': const Color(0xFFF59E0B),
      },
      {
        'label': 'My Subscriptions',
        'text': 'core_account_my_subscriptions'.tr,
        'asset': 'lib/assets/images/subscriptions.png',
        'bg': const Color(0xFFFFE8F3),
      },
    ];

    return GridView.builder(
      itemCount: actions.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      // No status-bar inset above an embedded grid.
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.35,
      ),
      itemBuilder: (context, index) {
        final action = actions[index];
        final asset = action['asset'] as String?;
        return GestureDetector(
          onTap: () {
            if (action['label'] == 'Orders') {
              // Opened on top of Profile (not by switching the bottom tab), so
              // Back from the list, and from an order, comes back to Profile.
              Get.to(() => const MyOrdersScreen());
            } else if (action['label'] == 'My Favourite') {
              Get.to(() => const MyFavouritesScreen());
            } else if (action['label'] == 'Reward & Referral') {
              Get.to(() => const RewardsReferralScreen());
            } else if (action['label'] == 'Saved Addresses') {
              Get.to(() => const SavedAddressesScreen());
            } else if (action['label'] == 'My Subscriptions') {
              Get.to(() => const MySubscriptionsScreen());
            } else if (action['label'] == 'My Schedules') {
              Get.to(() => const MySchedulesScreen());
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: action['bg'] as Color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: asset != null
                      ? Image.asset(
                          asset,
                          width: 22,
                          height: 22,
                          fit: BoxFit.contain,
                        )
                      : Icon(
                          action['icon'] as IconData,
                          color: action['fg'] as Color,
                          size: 22,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: action['label'] == 'My Favourite'
                      ? Obx(() {
                          final homeController =
                              Get.isRegistered<HomeController>()
                              ? Get.find<HomeController>()
                              : Get.put(HomeController());
                          final count = homeController.favouritesCount;
                          return Text(
                            count > 0
                                ? 'core_account_my_favourite_count'.trParams({
                                    'count': '$count',
                                  })
                                : 'core_account_my_favourite'.tr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.outfit(
                              color: const Color(0xFF2C2520),
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.2,
                            ),
                          );
                        })
                      : Text(
                          (action['text'] ?? action['label']) as String,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.outfit(
                            color: const Color(0xFF2C2520),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingsCard(BuildContext context) {
    final items = [
      {
        'label': 'Language',
        'text': 'core_account_language'.tr,
        'icon': Icons.language_rounded,
        'isLogout': false,
      },
      // Not in Figma: where unpaid Pay After Delivery orders are paid.
      {
        'label': 'Pay Later',
        'text': 'pad_title'.tr,
        'icon': Icons.receipt_long_outlined,
        'isLogout': false,
      },
      {
        'label': 'App Preferences',
        'text': 'core_account_app_preferences'.tr,
        'icon': Icons.settings_outlined,
        'isLogout': false,
      },
      {
        'label': 'Help & Support',
        'text': 'core_account_help_support'.tr,
        'icon': Icons.help_outline_rounded,
        'isLogout': false,
      },
      {
        'label': 'Support Messages',
        'text': 'orders_support_messages_title'.tr,
        'icon': Icons.support_agent_rounded,
        'isLogout': false,
        if (_supportUnread > 0) 'trailing': '$_supportUnread',
      },
      {
        'label': 'Terms & Conditions',
        'text': 'core_account_terms'.tr,
        'icon': Icons.description_outlined,
        'isLogout': false,
      },
      {
        'label': 'Privacy & Security',
        'text': 'core_account_privacy'.tr,
        'asset': 'lib/assets/images/sheild_icon.png',
        'isLogout': false,
      },
      {
        'label': 'About Us',
        'text': 'core_account_about_us'.tr,
        'icon': Icons.info_outline_rounded,
        'isLogout': false,
      },
      // App-store requirement: account deletion must be easy to find. It was
      // only in the hidden three-dots popup.
      {
        'label': 'Delete Account',
        'text': 'core_account_delete_account'.tr,
        'icon': Icons.delete_outline_rounded,
        'isLogout': false,
      },
      {
        'label': 'Logout',
        'text': 'core_account_logout'.tr,
        'icon': Icons.logout_rounded,
        'isLogout': true,
      },
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEAD8C9)),
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isLogout = item['isLogout'] == true;
          final isLast = index == items.length - 1;
          return Column(
            children: [
              InkWell(
                onTap: () {
                  if (isLogout) {
                    _openLogoutConfirmSheet();
                  } else if (item['label'] == 'Language') {
                    openLanguageSelection(context);
                  } else if (item['label'] == 'Pay Later') {
                    Get.to(() => const PayLaterScreen());
                  } else if (item['label'] == 'App Preferences') {
                    Get.to(() => const AppPreferencesScreen());
                  } else if (item['label'] == 'Help & Support') {
                    Get.to(() => const HelpSupportScreen());
                  } else if (item['label'] == 'Support Messages') {
                    Get.to(
                      () => const SupportMessagesScreen(),
                    )?.then((_) => _fetchSupportUnread());
                  } else if (item['label'] == 'Terms & Conditions') {
                    Get.to(
                      () => const TermsConditionsScreen(
                        isTermsAndConditions: true,
                      ),
                    );
                  } else if (item['label'] == 'Privacy & Security') {
                    Get.to(
                      () => TermsConditionsScreen(
                        title: 'core_account_privacy'.tr,
                        isPrivacyPolicy: true,
                      ),
                    );
                  } else if (item['label'] == 'About Us') {
                    Get.to(
                      () => TermsConditionsScreen(
                        title: 'core_account_about_us'.tr,
                        isAboutUs: true,
                      ),
                    );
                  } else if (item['label'] == 'Delete Account') {
                    _openDeleteConfirmSheet();
                  }
                },
                borderRadius: BorderRadius.vertical(
                  top: index == 0 ? const Radius.circular(18) : Radius.zero,
                  bottom: isLast ? const Radius.circular(18) : Radius.zero,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      item['asset'] != null
                          ? Image.asset(
                              item['asset'] as String,
                              width: 20,
                              height: 20,
                              fit: BoxFit.contain,
                              color: Colors.black,
                            )
                          : Icon(
                              item['icon'] as IconData,
                              color: isLogout
                                  ? AppColors.primaryOrange
                                  : Colors.black,
                              size: 20,
                            ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          (item['text'] ?? item['label']) as String,
                          style: AppFonts.outfit(
                            color: isLogout
                                ? AppColors.primaryOrange
                                : const Color(0xFF2C2520),
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (item['label'] == 'Language') ...[
                        Obx(
                          () => Text(
                            languageController().selectedLanguage.value,
                            style: AppFonts.outfit(
                              color: AppColors.primaryOrange,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ] else if (item['trailing'] != null) ...[
                        Text(
                          item['trailing'] as String,
                          style: AppFonts.outfit(
                            color: AppColors.primaryOrange,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isLogout
                            ? AppColors.primaryOrange
                            : const Color(0xFFA59A94),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (!isLast)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF3EFEA),
                  indent: 46,
                ),
            ],
          );
        }),
      ),
    );
  }

  /// Opens a social link from Admin; a bare WhatsApp number becomes wa.me
  /// and a link without a scheme gets https.
  Future<void> _openSocial(String network, String value) async {
    var link = value.trim();
    if (network == 'whatsapp' && !link.contains('/')) {
      link = 'https://wa.me/${link.replaceAll(RegExp(r'[^0-9]'), '')}';
    } else if (!link.startsWith('http')) {
      link = 'https://$link';
    }
    final uri = Uri.tryParse(link);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      showAppToast('core_request_failed'.tr);
    }
  }

  Widget _buildSocialRow() {
    // Only the networks Admin has a link for (customer/profile). They were
    // fixed icons, YouTube included, that did nothing on tap.
    final links = Get.isRegistered<ProfileRepository>()
        ? Get.find<ProfileRepository>().socialLinks
        : const <String, String>{};
    final socials = [
      for (final (network, label, asset) in const [
        ('instagram', 'Instagram', 'lib/assets/images/Instagram.png'),
        ('facebook', 'Facebook', 'lib/assets/images/facebook.png'),
        ('whatsapp', 'WhatsApp', 'lib/assets/images/whatsapp.png'),
      ])
        if (links[network] != null)
          {
            'network': network,
            'label': label,
            'asset': asset,
            'url': links[network]!,
          },
    ];
    if (socials.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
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
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: socials.map((social) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openSocial(social['network']!, social['url']!),
            child: _socialItem(social),
          );
        }).toList(),
      ),
    );
  }

  Widget _socialItem(Map<String, String> social) {
    return Column(
      children: [
        ClipOval(
          child: Image.asset(
            social['asset']!,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          social['label']!,
          style: AppFonts.outfit(
            color: const Color(0xFF2C2520),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _DeleteAccountSheet extends StatefulWidget {
  const _DeleteAccountSheet();

  @override
  State<_DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends State<_DeleteAccountSheet> {
  bool _deleting = false;

  /// The sheet stays open with a spinner on Yes while the server deletes the
  /// account; the session is kept if that fails.
  Future<void> _delete() async {
    if (_deleting) return;
    setState(() => _deleting = true);
    try {
      await Get.find<ProfileRepository>().deleteAccount(apiLanguageCode());
    } on ApiException catch (error) {
      if (mounted) Navigator.of(context).pop();
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
      return;
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
    Get.find<SessionStore>().clear();
    Get.offAll(() => const LoginScreen());
  }

  @override
  Widget build(BuildContext context) {
    // Back and a tap outside wait for the answer too.
    return PopScope(
      canPop: !_deleting,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
          24,
          28,
          24,
          MediaQuery.of(context).padding.bottom + 24,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'core_account_delete_account'.tr,
              style: AppFonts.outfit(
                color: const Color(0xFF2C2520),
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'core_account_delete_confirm'.tr,
              textAlign: TextAlign.center,
              style: AppFonts.outfit(
                color: const Color(0xFF7A6A60),
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _deleting ? null : _delete,
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F0EA),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: _deleting
                          ? const ButtonSpinner(color: Color(0xFFFF5216))
                          : Text(
                              'core_account_yes'.tr,
                              style: AppFonts.outfit(
                                color: const Color(0xFF2C2520),
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: GestureDetector(
                    onTap: _deleting ? null : () => Navigator.of(context).pop(),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Text(
                        'core_account_no'.tr,
                        style: AppFonts.outfit(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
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
}

class _LogoutSheet extends StatefulWidget {
  const _LogoutSheet();

  @override
  State<_LogoutSheet> createState() => _LogoutSheetState();
}

class _LogoutSheetState extends State<_LogoutSheet> {
  bool _isLoading = false;

  Future<void> _handleLogout() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    final session = Get.find<SessionStore>();
    String? toastMsg;

    try {
      if (session.token != null && session.token!.isNotEmpty) {
        await PushNotifications.clearToken();
        toastMsg = await Get.find<AuthRepository>().logout(apiLanguageCode());
      }
    } on ApiException catch (error) {
      debugPrint('Logout API error: ${error.message}');
      toastMsg = error.message;
    } catch (e) {
      debugPrint('Logout unexpected error: $e');
    } finally {
      await session.clear();
      if (Get.isRegistered<HomeController>()) {
        Get.find<HomeController>()
          ..resetForLogout()
          ..currentNavIndex.value = HomeController.navHome;
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
      Get.offAll(() => const LoginScreen());
      showAppToast(
        toastMsg?.isNotEmpty == true ? toastMsg! : 'core_account_logged_out'.tr,
        backgroundColor: AppColors.primaryOrange,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        24,
        28,
        24,
        MediaQuery.of(context).padding.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'core_account_logout'.tr,
            style: AppFonts.outfit(
              color: const Color(0xFF2C2520),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'core_account_logout_confirm'.tr,
            textAlign: TextAlign.center,
            style: AppFonts.outfit(
              color: const Color(0xFF2C2520),
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _isLoading ? null : () => Navigator.of(context).pop(),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F0EA),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Text(
                      'core_account_no'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: GestureDetector(
                  onTap: _isLoading ? null : _handleLogout,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF5216), Color(0xFFFFAE00)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            'core_account_yes'.tr,
                            style: AppFonts.outfit(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
