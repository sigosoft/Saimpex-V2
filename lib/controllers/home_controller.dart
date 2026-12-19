import '../utils/guest_gate.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'select_location_controller.dart';
import '../core/network/api_exception.dart';
import '../core/storage/session_store.dart';
import '../models/chat_repository.dart';
import '../models/general_repository.dart';
import '../models/profile_repository.dart';
import '../utils/api_language.dart';
import '../utils/toast_helper.dart';
import '../utils/currency.dart';
import '../utils/item_notes.dart';

class HomeController extends GetxController {
  static const int navHome = 0;
  static const int navChat = 1;
  static const int navBookings = 2;
  static const int navServices = 3;
  static const int navOrders = 4;
  static const int navCart = 5;
  static const int navProfile = 6;
  static const int navMaxIndex = 6;

  // Active bottom navigation index
  final currentNavIndex = 0.obs;

  // Active service category index (All, Food, Grocery, etc.)
  final selectedCategoryIndex = 0.obs;

  // Active subcategory index inside CategoryScreen (All, Meals, Breakfast, etc.)
  final selectedSubcategoryIndex = 0.obs;

  // Top banner slider active index
  final bannerSliderIndex = 0.obs;

  // Grocery mid-page banner slider active index
  final groceryBannerSliderIndex = 0.obs;

  // Water mid-page banner slider active index
  final waterBannerSliderIndex = 0.obs;

  // Pharmacy mid-page banner slider active index
  final pharmacyBannerSliderIndex = 0.obs;

  /// Favourited stores/restaurants with full card data for My Favourites.
  final favourites = <Map<String, dynamic>>[].obs;

  /// Kept in sync for any legacy ID-only checks.
  final likedItems = <String>[].obs;

  /// When >= 0, [MyOrdersScreen] opens on this category once then resets.
  final pendingOrdersCategoryIndex = (-1).obs;

  /// Active cart items count for bottom navigation badge.
  final cartItemCount = 0.obs;

  /// Unread chat messages over all conversations, for the Chat tab's badge.
  final chatUnreadCount = 0.obs;
  DateTime? _chatUnreadAt;

  /// Reloads [chatUnreadCount] from the conversation list. Throttled to once
  /// every 15 s unless [force]; a failed call keeps the number shown.
  Future<void> loadChatUnread({bool force = false}) async {
    if (!_signedIn) {
      chatUnreadCount.value = 0;
      return;
    }
    final last = _chatUnreadAt;
    if (!force &&
        last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 15)) {
      return;
    }
    _chatUnreadAt = DateTime.now();
    try {
      final list = await ChatRepository.ensure().getAllConversations(
        language: apiLanguageCode(),
      );
      chatUnreadCount.value = ChatRepository.unreadTotal(list);
    } catch (_) {
      // Keep whatever is shown; the next trigger retries.
    }
  }

  /// The Messages screen already has the list: use its total.
  void setChatUnread(int count) {
    chatUnreadCount.value = count < 0 ? 0 : count;
    _chatUnreadAt = DateTime.now();
  }

  /// Total amount of the active cart, shown beside the count in the cart bar.
  final cartAmount = 0.0.obs;

  /// Active cart product details so that tapping Cart in bottom navigation bar displays the added product.
  Map<String, dynamic>? lastCartItem;

  int get favouritesCount => favourites.length;

  void updateCartItemCount(int count) {
    cartItemCount.value = count < 0 ? 0 : count;
    if (count == 0) {
      lastCartItem = null;
    }
  }

  void setCartItem({
    String? storeName,
    String? itemName,
    String? itemPortion,
    dynamic basePrice,
    String? itemImage,
    int quantity = 1,
  }) {
    int parsedPrice = 50;
    if (basePrice is num) {
      parsedPrice = basePrice.toInt();
    } else if (basePrice is String) {
      parsedPrice =
          int.tryParse(basePrice.replaceAll(RegExp(r'[^0-9]'), '')) ?? 50;
    }

    final count = quantity < 1 ? 1 : quantity;
    lastCartItem = {
      'storeName': storeName,
      'itemName': itemName,
      'itemPortion': itemPortion,
      'basePrice': parsedPrice,
      'itemImage': itemImage,
    };
    cartItemCount.value = count;
  }

  void clearCart() {
    ItemNotes.clear();
    lastCartItem = null;
    cartItemCount.value = 0;
    cartAmount.value = 0;
  }

  /// Tabs that only make sense with an account; guests get the login sheet.
  static const _accountTabs = {
    navChat,
    navBookings,
    navOrders,
    navProfile,
  }; // Cart works for guests (§19)

  void selectNavigation(int index) {
    if (_accountTabs.contains(index) && !GuestGate.ensureLoggedIn()) return;
    currentNavIndex.value = index;
    if (index == navHome) {
      loadHome();
    }
    unawaited(loadChatUnread());
  }

  void goToOrdersTab({int categoryIndex = 0}) {
    pendingOrdersCategoryIndex.value = categoryIndex;
    selectNavigation(navOrders);
  }

  int consumePendingOrdersCategory(int fallback) {
    final pending = pendingOrdersCategoryIndex.value;
    pendingOrdersCategoryIndex.value = -1;
    if (pending < 0) return fallback;
    return pending;
  }

  void selectCategory(int index) {
    selectedCategoryIndex.value = index;
  }

  void selectSubcategory(int index) {
    selectedSubcategoryIndex.value = index;
  }

  void updateBannerIndex(int index) {
    bannerSliderIndex.value = index;
  }

  void updateGroceryBannerIndex(int index) {
    groceryBannerSliderIndex.value = index;
  }

  void updateWaterBannerIndex(int index) {
    waterBannerSliderIndex.value = index;
  }

  void updatePharmacyBannerIndex(int index) {
    pharmacyBannerSliderIndex.value = index;
  }

  bool get _signedIn {
    if (!Get.isRegistered<SessionStore>()) return false;
    final token = Get.find<SessionStore>().token;
    return token != null && token.isNotEmpty;
  }

  /// Hearts or un-hearts a card. Signed-in customers' favourites are saved
  /// with customer/favourites/toggle; a failed save is undone.
  void toggleLike(String itemId, [Map<String, dynamic>? item]) {
    if (itemId.isEmpty) return;

    final existingIndex = favourites.indexWhere(
      (e) => (e['id'] ?? '').toString() == itemId,
    );
    final removed = existingIndex >= 0 ? favourites[existingIndex] : null;

    if (removed != null) {
      favourites.removeAt(existingIndex);
      likedItems.remove(itemId);
    } else {
      final data = Map<String, dynamic>.from(item ?? {});
      data['id'] = itemId;
      if (data['title'] == null && data['name'] != null) {
        data['title'] = data['name'];
      }
      if (data['subtitle'] == null) {
        data['subtitle'] = data['category'] ?? data['subtitle'] ?? '';
      }
      data.putIfAbsent('title', () => 'Favourite');
      data.putIfAbsent('subtitle', () => '');
      data.putIfAbsent('image', () => '');
      favourites.add(data);
      if (!likedItems.contains(itemId)) {
        likedItems.add(itemId);
      }
    }

    if (!_signedIn || !Get.isRegistered<ProfileRepository>()) return;
    final added = removed == null;
    Get.find<ProfileRepository>()
        .setFavourite(
          itemId: itemId,
          favourite: added,
          card: added
              ? {
                  for (final entry in favourites.last.entries)
                    if (entry.key != 'id' &&
                        (entry.value is String || entry.value is num))
                      entry.key: entry.value,
                }
              : const {},
          language: apiLanguageCode(),
        )
        .catchError((Object error) {
          // Put the heart back the way it was.
          if (added) {
            favourites.removeWhere((e) => (e['id'] ?? '').toString() == itemId);
            likedItems.remove(itemId);
          } else {
            favourites.add(removed);
            if (!likedItems.contains(itemId)) likedItems.add(itemId);
          }
          if (error is ApiException) {
            showAppToast(
              error.message,
              backgroundColor: const Color(0xFFEF4444),
            );
          }
        });
  }

  /// The signed-in customer's saved favourites (customer/favourites).
  Future<void> loadFavourites() async {
    if (!_signedIn || !Get.isRegistered<ProfileRepository>()) return;
    try {
      final rows = await Get.find<ProfileRepository>().favourites(
        apiLanguageCode(),
      );
      favourites.assignAll(rows);
      likedItems.assignAll([
        for (final row in rows) (row['id'] ?? '').toString(),
      ]);
    } on ApiException {
      // Keep whatever is shown; the next home load retries.
    }
  }

  /// Forgets the signed-out customer's favourites, wallet and profile.
  void resetForLogout() {
    favourites.clear();
    likedItems.clear();
    walletBalance.value = '';
    walletCurrency.value = '';
    unreadNotifications.value = 0;
    chatUnreadCount.value = 0;
    _chatUnreadAt = null;
    profileImage.value = '';
  }

  bool isLiked(String itemId) {
    return favourites.any((e) => (e['id'] ?? '').toString() == itemId);
  }

  final homeLoaded = false.obs;
  final homeLoading = false.obs;
  final walletBalance = ''.obs;
  final walletCurrency = ''.obs;

  /// Unread notifications (homeHub `unread_notifications`, #183): the Home
  /// bell badge.
  final unreadNotifications = 0.obs;
  final profileImage = ''.obs;
  final homeVerticals = <Map<String, dynamic>>[].obs;
  final homeSliders = <Map<String, dynamic>>[].obs;
  final homePromos = <Map<String, dynamic>>[].obs;
  final homeTrending = <Map<String, dynamic>>[].obs;
  final homeRecentOrders = <Map<String, dynamic>>[].obs;
  final homeUnder30 = <Map<String, dynamic>>[].obs;
  final homeTopGrocery = <Map<String, dynamic>>[].obs;
  final homeTrusted = <Map<String, dynamic>>[].obs;
  final homeSuppliers = <Map<String, dynamic>>[].obs;
  final homeBanners = <Map<String, dynamic>>[].obs;
  final homeSections = <String, Map<String, String>>{}.obs;

  int _homeRequest = 0;

  /// Whether a vertical (food, laundry, car_wash, …) is switched on. homeHub
  /// only lists enabled verticals (disabled ones are dropped when parsed), so
  /// a slug missing from a loaded list is off. Until home loads, everything
  /// counts as on; the server still refuses a switched-off service with 422.
  bool isVerticalEnabled(String slug) {
    if (homeVerticals.isEmpty) return true;
    return homeVerticals.any((vertical) => vertical['slug'] == slug);
  }

  String get walletLabel {
    final amount = walletBalance.value.trim();
    final currency = walletCurrency.value.trim();
    if (amount.isEmpty) return currency;
    // The server sends "MRU"; show it in the app language (أوقية in Arabic).
    if (currency.isEmpty || currency.toUpperCase() == 'MRU') {
      return mruAmount(amount);
    }
    return '$amount $currency';
  }

  /// Server title in the app's language, else the app's own translation,
  /// else the server's English title.
  String sectionTitle(String key) {
    final title = homeSections[key]?['title']?.trim() ?? '';
    if (title.isNotEmpty) return title;
    final translated = _sectionTitleFallback(key);
    if (translated.isNotEmpty) return translated;
    return homeSections[key]?['title_en']?.trim() ?? '';
  }

  String _sectionTitleFallback(String key) {
    switch (key) {
      case 'trending':
        return 'core_home_trending'.tr;
      case 'recent_orders':
        return 'core_home_recent_orders'.tr;
      case 'under_30_minutes':
        return 'core_home_under_30'.tr;
      case 'top_grocery':
        return 'core_home_top_grocery'.tr;
      case 'trusted_pharmacies':
        return 'core_home_trusted_pharmacies'.tr;
      case 'top_rated_suppliers':
        return 'core_home_top_suppliers'.tr;
      default:
        return '';
    }
  }

  String sectionSeeAll(String key) {
    final seeAll = homeSections[key]?['seeAll']?.trim() ?? '';
    if (seeAll.isNotEmpty) return seeAll;
    switch (key) {
      case 'trending':
        return 'food';
      case 'recent_orders':
        return 'orders';
      case 'under_30_minutes':
        return 'food';
      case 'top_grocery':
        return 'grocery';
      case 'trusted_pharmacies':
        return 'pharmacy';
      case 'top_rated_suppliers':
        return 'water';
      default:
        return '';
    }
  }

  Map<String, dynamic>? bannerFor(String section) {
    for (final banner in homeBanners) {
      if (banner['section'] == section) return banner;
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    loadHome();
  }

  Future<void> loadHome() async {
    if (!Get.isRegistered<GeneralRepository>()) return;
    unawaited(loadFavourites());
    unawaited(loadChatUnread(force: true));
    final request = ++_homeRequest;
    homeLoading.value = true;
    try {
      double lat = SelectLocationController.selectedLatitude;
      double lng = SelectLocationController.selectedLongitude;
      if (lat == 0.0 && lng == 0.0) {
        lat = 18.0735;
        lng = -15.9582;
      }
      final home = await Get.find<GeneralRepository>().fetchHome(
        latitude: lat,
        longitude: lng,
        language: apiLanguageCode(),
      );
      if (request != _homeRequest) return;
      _applyHomeLocation(home);
      walletBalance.value = home['walletBalance']?.toString() ?? '';
      walletCurrency.value = home['walletCurrency']?.toString() ?? '';
      unreadNotifications.value = home['unreadNotifications'] as int? ?? 0;
      profileImage.value = home['profileImage']?.toString() ?? '';
      homeVerticals.assignAll(_maps(home['verticals']));
      homeSliders.assignAll(_maps(home['sliders']));
      homePromos.assignAll(_maps(home['promos']));
      homeTrending.assignAll(_maps(home['trending']));
      homeRecentOrders.assignAll(_maps(home['recentOrders']));
      homeUnder30.assignAll(_maps(home['under30']));
      homeTopGrocery.assignAll(_maps(home['topGrocery']));
      homeTrusted.assignAll(_maps(home['trustedPharmacies']));
      homeSuppliers.assignAll(_maps(home['topSuppliers']));
      homeBanners.assignAll(_maps(home['banners']));
      final sections = home['sections'];
      homeSections.clear();
      if (sections is Map) {
        sections.forEach((key, value) {
          if (value is Map) {
            homeSections[key.toString()] = {
              'title': value['title']?.toString() ?? '',
              'title_en': value['title_en']?.toString() ?? '',
              'seeAll': value['seeAll']?.toString() ?? '',
            };
          }
        });
      }
      for (final list in [
        homeTrending,
        homeUnder30,
        homeTopGrocery,
        homeTrusted,
        homeSuppliers,
      ]) {
        for (final item in list) {
          final id = (item['id'] ?? '').toString();
          if (id.isNotEmpty &&
              item['isFavourite'] == true &&
              !likedItems.contains(id)) {
            likedItems.add(id);
          }
        }
      }
      homeLoaded.value = true;
    } on ApiException catch (error) {
      if (request != _homeRequest) return;
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (request == _homeRequest) homeLoading.value = false;
    }
  }

  void _applyHomeLocation(Map<String, dynamic> home) {
    final address = home['locationAddress']?.toString().trim() ?? '';
    final city = home['locationCity']?.toString().trim() ?? '';
    final latitude = home['locationLatitude'] as double?;
    final longitude = home['locationLongitude'] as double?;
    final label = address.isNotEmpty
        ? address
        : city.isNotEmpty
        ? city
        : '';
    if (label.isEmpty && latitude == null && longitude == null) return;
    SelectLocationController.applyFetchedLocation(
      address: label,
      latitude: latitude,
      longitude: longitude,
    );
  }

  List<Map<String, dynamic>> _maps(dynamic raw) {
    if (raw is! List) return const [];
    return raw.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }
}
