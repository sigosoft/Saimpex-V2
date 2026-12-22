import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../controllers/onboarding_controller.dart';
import 'widgets/language_selector.dart';
import 'widgets/next_button.dart';
import 'widgets/page_indicator.dart';

import '../utils/app_fonts.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Inject the controller using Get.put
    final controller = Get.put(OnboardingController());
    controller.leaveIfEmpty = true;
    if (!controller.loading.value && controller.splashSlides.isEmpty) {
      // Already loaded with nothing to show (e.g. rebuilt after the request).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (controller.splashSlides.isEmpty) controller.openShell();
      });
    }
    final orientation = MediaQuery.of(context).orientation;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E0E),
        body: orientation == Orientation.portrait
            ? _buildPortraitLayout(context, controller)
            : _buildLandscapeLayout(context, controller),
      ),
    );
  }

  Widget _buildPortraitLayout(
    BuildContext context,
    OnboardingController controller,
  ) {
    final size = MediaQuery.of(context).size;
    final padding = MediaQuery.of(context).padding;

    return Stack(
      children: [
        // PageView for screens content
        _OnboardingPageView(
          controller: controller,
          itemBuilder: (context, index) {
            final page = controller.pageAt(index);
            return Stack(
              children: [
                // Top Collage Image
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: size.height * 0.66,
                  child: _OnboardingImage(path: page.imagePath, index: index),
                ),
                // Premium gradient overlay to blend image into the dark bottom area
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: size.height * 0.66,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.black.withValues(alpha: 0.35),
                          Colors.transparent,
                          const Color(0xFF0E0E0E),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
                // Heading & Description Text
                Positioned(
                  bottom:
                      size.height * 0.16 +
                      20, // Perfectly above indicator controls
                  left: 24,
                  right: 24,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        page.title,
                        style: AppFonts.outfit(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          height: 1.15,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        page.description,
                        style: AppFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        // Top Navigation Header (Language selector + SKIP button)
        Positioned(
          top: padding.top + 16,
          left: 20,
          right: 20,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const LanguageSelector(),
              GestureDetector(
                onTap: controller.skipPage,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    'core_onboarding_skip'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFFFF5216),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Bottom Action Controls (Indicators + Next Button)
        Positioned(
          bottom: padding.bottom + 24,
          left: 24,
          right: 24,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [PageIndicator(), NextButton()],
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(
    BuildContext context,
    OnboardingController controller,
  ) {
    final size = MediaQuery.of(context).size;
    final padding = MediaQuery.of(context).padding;

    return Stack(
      children: [
        // PageView with landscape row adaptation
        _OnboardingPageView(
          controller: controller,
          itemBuilder: (context, index) {
            final page = controller.pageAt(index);
            return Row(
              children: [
                // Left Collage Column
                Expanded(
                  flex: 5,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      _OnboardingImage(path: page.imagePath, index: index),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.black.withValues(alpha: 0.3),
                              Colors.transparent,
                              const Color(0xFF0E0E0E),
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Right Text Column
                Expanded(
                  flex: 5,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      32,
                      padding.top + 80,
                      32,
                      padding.bottom + 80,
                    ),
                    color: const Color(0xFF0E0E0E),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          page.title.replaceAll('\n', ' '),
                          style: AppFonts.outfit(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          page.description,
                          style: AppFonts.outfit(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 14,
                            fontWeight: FontWeight.w400,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        // Shared Top Navigation
        Positioned(
          top: padding.top + 12,
          left: 24,
          right: 24,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const LanguageSelector(),
              GestureDetector(
                onTap: controller.skipPage,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    'core_onboarding_skip'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFFFF5216),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Shared Bottom Navigation Overlay
        PositionedDirectional(
          bottom: padding.bottom + 16,
          end: 32,
          start: size.width * 0.5 + 32,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [PageIndicator(), NextButton()],
          ),
        ),
      ],
    );
  }
}

class _OnboardingPageView extends StatefulWidget {
  const _OnboardingPageView({
    required this.controller,
    required this.itemBuilder,
  });

  final OnboardingController controller;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  State<_OnboardingPageView> createState() => _OnboardingPageViewState();
}

class _OnboardingPageViewState extends State<_OnboardingPageView> {
  Worker? _slidesWorker;
  Worker? _languageWorker;

  @override
  void initState() {
    super.initState();
    _slidesWorker = ever(widget.controller.splashSlides, (_) {
      if (mounted) setState(() {});
    });
    _languageWorker = ever(widget.controller.selectedLanguage, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _slidesWorker?.dispose();
    _languageWorker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: widget.controller.pageController,
      onPageChanged: widget.controller.onPageChanged,
      itemCount: widget.controller.pageCount,
      itemBuilder: widget.itemBuilder,
    );
  }
}

class _OnboardingImage extends StatelessWidget {
  const _OnboardingImage({required this.path, required this.index});

  final String path;
  final int index;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(color: Color(0xFF1A1A1A));
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
            frame == null && !wasSynchronouslyLoaded ? placeholder : child,
        errorBuilder: (_, _, _) => placeholder,
      );
    }
    return placeholder;
  }
}
