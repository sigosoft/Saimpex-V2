import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'controllers/home_controller.dart';
import 'core/app_dependencies.dart';
import 'core/crash/crash_reporting.dart';
import 'core/network/app_environment.dart';
import 'core/network/dio_client.dart';
import 'core/update/app_update.dart';
import 'core/push/push_notifications.dart';
import 'core/storage/session_store.dart';
import 'l10n/app_locale.dart';
import 'utils/guest_gate.dart';
import 'controllers/onboarding_controller.dart';
import 'l10n/app_translations.dart';
import 'models/auth_repository.dart';
import 'utils/toast_helper.dart';
import 'views/login_screen.dart';
import 'views/main_shell_screen.dart';
import 'views/onboarding_screen.dart';
import 'widgets/force_update_guard.dart';
import 'widgets/no_internet_guard.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CrashReporting.init();
  // First: which server, and that server's saved session.
  await AppEnvironment.init();
  await AppLocale.load();
  await OnboardingController.loadSeen();
  await AppDependencies.init();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  Get.find<DioClient>().onSessionExpired = _handleSessionExpired;
  Get.find<DioClient>().onServerDown = AppUpdate.showServerDown;
  Get.find<DioClient>().onLoginRequired = GuestGate.prompt;
  runApp(const MyApp());
  // Newer version in Admin → App versions: show the Update screen.
  unawaited(Future.delayed(const Duration(seconds: 2), AppUpdate.check));
  unawaited(_confirmStoredSession());
  unawaited(PushNotifications.init());
}

/// The server refused the session (401): clear it and go back to Login once,
/// with one message, instead of an error toast on every request.
void _handleSessionExpired() {
  final session = Get.find<SessionStore>();
  if (!session.isLoggedIn.value) return;
  // clear() drops the token at once, so later 401s don't land here again.
  unawaited(session.clear());
  if (Get.isRegistered<HomeController>()) {
    Get.find<HomeController>()
      ..resetForLogout()
      ..currentNavIndex.value = HomeController.navHome;
  }
  Get.offAll(() => const LoginScreen());
  showAppToast('core_session_expired'.tr);
}

Future<void> _confirmStoredSession() async {
  if (!Get.isRegistered<SessionStore>() ||
      !Get.isRegistered<AuthRepository>()) {
    return;
  }
  final session = Get.find<SessionStore>();
  final token = session.token;
  if (token == null || token.isEmpty) return;

  final valid = await Get.find<AuthRepository>().customerCheck();
  if (!valid) await session.clear();
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      // Direction-aware slide between screens (mirrors in Arabic), quick enough not to slow anyone down.
      defaultTransition: Transition.cupertino,
      transitionDuration: const Duration(milliseconds: 300),
      title: 'Saimpex V2',
      debugShowCheckedModeBanner: false,
      // UI strings come from AppTranslations; Arabic lays the app out right
      // to left through the Flutter localisation delegates.
      translations: AppTranslations(),
      locale: AppLocale.locale,
      fallbackLocale: AppLocale.fallbackLocale,
      supportedLocales: AppLocale.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: ThemeMode.light,
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: const Color(0xFFFF5216),
        scaffoldBackgroundColor: const Color(0xFFFAF6F0),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
        ),
      ),
      builder: (context, child) {
        return ForceUpdateGuard(
          child: NoInternetGuard(child: child ?? const SizedBox.shrink()),
        );
      },
      home: _startScreen(),
    );
  }
}

Widget _startScreen() {
  if (!Get.isRegistered<SessionStore>()) {
    return const OnboardingScreen();
  }
  final token = Get.find<SessionStore>().token;
  if (token != null && token.isNotEmpty) {
    return const MainShellScreen();
  }
  // Guests browse without logging in once they have seen the welcome slides
  // (and picked a language) (V2_DECISIONS §17).
  if (OnboardingController.seen) return const MainShellScreen();
  return const OnboardingScreen();
}
