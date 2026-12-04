import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Crash reporting (Firebase Crashlytics, project saimpex-customer).
///
/// The app logged only API errors, never crashes, and the client reports
/// issues at night (1 Dec 2026 meeting: add Crashlytics to every mobile app).
/// Uncaught Flutter and async errors are sent in release builds only, so
/// crashes on developers' phones do not fill the dashboard. If Firebase is
/// not configured, the app runs without it.
class CrashReporting {
  CrashReporting._();

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
      await FirebaseCrashlytics.instance
          .setCrashlyticsCollectionEnabled(!kDebugMode);
    } catch (error) {
      debugPrint('Crash reporting off: $error');
      return;
    }

    final previousFlutterHandler = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      if (previousFlutterHandler != null) {
        previousFlutterHandler(details);
      } else {
        FlutterError.presentError(details);
      }
      FirebaseCrashlytics.instance.recordFlutterError(details);
    };

    final previousAsyncHandler = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return previousAsyncHandler?.call(error, stack) ?? true;
    };
  }
}
