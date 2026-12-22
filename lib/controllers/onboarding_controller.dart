import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/api_exception.dart';
import '../l10n/app_locale.dart';
import '../models/general_repository.dart';
import '../models/onboarding_model.dart';
import '../views/main_shell_screen.dart';
import '../utils/toast_helper.dart';

class OnboardingController extends GetxController {
  final pageController = PageController();
  final currentIndex = 0.obs;
  final selectedLanguage = AppLocale.label.obs;
  final splashSlides = <Map<String, dynamic>>[].obs;

  /// True until the splash request has finished (slides or not).
  final loading = true.obs;

  /// Set by the onboarding screen: with no slides from the server there is
  /// nothing to show, so the app opens straight into the shell.
  bool leaveIfEmpty = false;

  int get pageCount => splashSlides.length;

  bool get isLastPage => currentIndex.value == pageCount - 1;

  OnboardingModel pageAt(int index) {
    final slide = splashSlides[index.clamp(0, splashSlides.length - 1)];
    final content = _localizedContent(slide);
    final parts = content.split(RegExp(r'\r?\n\s*\r?\n'));
    final title = parts.first.trim();
    final description = parts.length > 1
        ? parts.sublist(1).join('\n\n').trim()
        : '';
    return OnboardingModel(
      title: title,
      description: description,
      imagePath: slide['image']?.toString() ?? '',
    );
  }

  String _localizedContent(Map<String, dynamic> slide) {
    final language = _languageCode(selectedLanguage.value);
    for (final code in [language, 'en', 'fr', 'ar']) {
      final value = slide['content_$code']?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  String _languageCode(String language) => AppLocale.codeFor(language);

  bool _splashRequested = false;

  @override
  void onInit() {
    super.onInit();
    loadSplash();
  }

  Future<void> loadSplash() async {
    if (_splashRequested || !Get.isRegistered<GeneralRepository>()) return;
    _splashRequested = true;
    try {
      final slides = await Get.find<GeneralRepository>().fetchSplash(
        _languageCode(selectedLanguage.value),
      );
      splashSlides.assignAll(
        slides.where(
          (slide) =>
              _localizedContent(slide).isNotEmpty ||
              (slide['image']?.toString() ?? '').isNotEmpty,
        ),
      );
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      loading.value = false;
      if (splashSlides.isEmpty && leaveIfEmpty) openShell();
    }
  }

  /// Nothing to show: go in without marking the slides as seen, so the next
  /// launch asks the server again.
  void openShell() {
    Get.offAll(() => const MainShellScreen(), transition: Transition.fadeIn);
  }

  void onPageChanged(int index) {
    currentIndex.value = index;
  }

  static const _seenKey = 'onboarding_seen';
  static bool seen = false;

  static Future<void> loadSeen() async {
    final prefs = await SharedPreferences.getInstance();
    seen = prefs.getBool(_seenKey) ?? false;
  }

  /// After the slides, guests go straight into the app; login is asked only
  /// when an action needs an account (V2_DECISIONS §17).
  Future<void> _finish() async {
    seen = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
    Get.offAll(() => const MainShellScreen(), transition: Transition.fadeIn);
  }

  void nextPage() {
    if (isLastPage) {
      _finish();
    } else {
      pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void skipPage() => _finish();

  Future<void> setLanguage(String language) async {
    selectedLanguage.value = language;
    await AppLocale.change(language);
    showAppToast(
      'language_switched'.trParams({'language': language}),
      backgroundColor: Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }
}
