import '../network/app_environment.dart';
import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import '../../controllers/home_controller.dart';
import '../../models/auth_repository.dart';
import '../../models/order_repository.dart';
import '../../utils/api_language.dart';
import '../../views/order_detail_screen.dart';
import '../../views/pharmacy/pharmacy_item_order_detail_screen.dart';
import '../../views/notifications_screen.dart';
import '../../views/pharmacy/my_prescriptions_screen.dart';
import '../../views/support_messages_screen.dart';
import '../../views/driver_chat_screen.dart';
import '../calls/call_manager.dart';
import '../calls/call_system.dart';
import '../storage/session_store.dart';

/// Firebase push for the customer app (C17).
///
/// The token goes to `customer/updateFcmToken` (API §6.45) after login and on
/// every refresh, and is cleared before logout. Pushes arriving while the app
/// is open are shown on the `customer` channel the server targets. Tapping a
/// push opens the support thread for `admin_message` (with `order_id`) and the
/// notifications list for everything else: order status pushes carry no data
/// yet.
///
/// Firebase reads its settings from `android/app/google-services.json`
/// (project `saimpex-customer`, app `app.saimpex`). Without them, for example
/// on iOS until `GoogleService-Info.plist` is added in Xcode, push is off and
/// the rest of the app is unaffected.
class PushNotifications {
  PushNotifications._();

  static const _channel = AndroidNotificationChannel(
    'customer',
    'SAIMPEX',
    description: 'Orders, bookings and messages',
    importance: Importance.high,
  );

  static final _local = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static String? _sentToken;

  static Future<void> init() async {
    try {
      await Firebase.initializeApp();
    } catch (error) {
      debugPrint('Push disabled: Firebase is not configured ($error)');
      return;
    }
    _ready = true;
    await AppEnvironment.resetPushTokenIfSwitched(
      // ignore: deprecated_member_use
      FirebaseMessaging.instance.deleteToken,
    );
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    // In-app calls with the driver: system call screens and their events.
    await CallSystem.init();

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _openPayload(response.payload),
    );
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(_channel);

    final messaging = FirebaseMessaging.instance;
    // iOS shows pushes itself while the app is open; Android needs _show.
    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
    FirebaseMessaging.onMessage.listen((message) {
      if (_handleCallPush(message.data, foreground: true)) return;
      // The driver wrote in the order chat: if that chat is open, it just
      // reloads; otherwise the notification shows (a tap opens the chat).
      if (message.data['type'] == 'order_chat' &&
          DriverChatScreen.refreshIfOpen(
            int.tryParse('${message.data['order_id'] ?? ''}'),
          )) {
        return;
      }
      if (message.data['type'] == 'chat' &&
          Get.isRegistered<HomeController>()) {
        unawaited(Get.find<HomeController>().loadChatUnread(force: true));
      }
      _show(message);
    });
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
    // The server sends to FCM registration tokens (message.token), not to the
    // installation IDs that the newer register()/onRegistered API returns.
    // ignore: deprecated_member_use
    messaging.onTokenRefresh.listen(_sendToken);

    // Asked once signed in, when there are orders to hear about; it popped up
    // on the very first screen, before onboarding (CA-02).
    final session = Get.find<SessionStore>();
    ever<bool>(session.isLoggedIn, (loggedIn) {
      if (!loggedIn) return;
      unawaited(_requestPermission());
      unawaited(syncToken());
    });
    if (session.isLoggedIn.value) {
      unawaited(_requestPermission());
      unawaited(syncToken());
    }

    // The app was opened by tapping a push while it was closed.
    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      // Let the first screen settle before navigating.
      Future.delayed(const Duration(seconds: 1), () => _open(initial.data));
    }
  }

  /// Sends the current token to the server for the signed-in customer.
  static bool _permissionAsked = false;

  /// The system notification prompt (Android 13+, iOS), once per app run.
  static Future<void> _requestPermission() async {
    if (_permissionAsked) return;
    _permissionAsked = true;
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await FirebaseMessaging.instance.requestPermission();
  }

  static Future<void> syncToken() async {
    if (!_ready) return;
    try {
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _sendToken(token);
      unawaited(CallSystem.syncVoipToken());
    } catch (error) {
      debugPrint('Push token not available: $error');
    }
  }

  /// Unlinks this device from the account; call before logging out.
  static Future<void> clearToken() async {
    // This iPhone stops ringing for the account being logged out.
    await CallSystem.clearVoipToken();
    if (!_ready || _sentToken == null) return;
    try {
      await Get.find<AuthRepository>().updateFcmToken('');
    } catch (_) {
      // Logging out continues; the server moves the token on next login.
    }
    _sentToken = null;
  }

  static Future<void> _sendToken(String token) async {
    final session = Get.find<SessionStore>();
    if (!session.isLoggedIn.value || token == _sentToken) return;
    try {
      await Get.find<AuthRepository>().updateFcmToken(token);
      _sentToken = token;
    } catch (error) {
      debugPrint('Push token not saved: $error');
    }
  }

  static Future<void> _show(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null || GetPlatform.isIOS) return;
    // The server's tag: an order's newer update replaces its older one, so
    // alerts never reach Android's limit, after which nothing was shown.
    final tag =
        notification.android?.tag ??
        'order_${message.data['order_id'] ?? message.data['type'] ?? ''}';
    await _local.show(
      id: 0,
      title: notification.title,
      body: notification.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          tag: tag,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  static void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final data = jsonDecode(payload);
      if (data is Map) _open(Map<String, dynamic>.from(data));
    } catch (_) {
      _open(const {});
    }
  }

  static void _open(Map<String, dynamic> data) {
    if (!Get.find<SessionStore>().isLoggedIn.value) return;
    final orderId = int.tryParse('${data['order_id'] ?? ''}');
    if (data['type'] == 'admin_message' && orderId != null) {
      Get.to(() => SupportThreadScreen(orderId: orderId));
      return;
    }
    // The order's driver wrote (backend DriverChatController, 18 Dec).
    if (data['type'] == 'order_chat' && orderId != null) {
      DriverChatScreen.open(orderId);
      return;
    }
    // Chat and pharmacy quote pushes carry their type (backend 41739a8).
    if (data['type'] == 'chat' && Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().selectNavigation(HomeController.navChat);
      return;
    }
    if (data['type'] == 'prescription') {
      Get.to(() => const MyPrescriptionsScreen());
      return;
    }
    // Order updates and substitutions carry order_id + order_type (backend c46b7bf).
    if ((data['type'] == 'order_status' || data['type'] == 'substitution') &&
        orderId != null) {
      openOrder(orderId, int.tryParse('${data['order_type'] ?? ''}') ?? 0);
      return;
    }
    Get.to(() => const NotificationsScreen());
  }

  /// Food → Order Details; grocery, pharmacy and local store → their order
  /// screen (where substitutions show); other types → the Orders tab.
  static Future<void> openOrder(int orderId, int orderType) async {
    switch (orderType) {
      case 1:
        try {
          final detail = await Get.find<OrderRepository>().catalogOrderDetail(
            orderId: orderId,
            language: apiLanguageCode(),
          );
          final code = detail['order_code'];
          if (code != null) {
            Get.to(() => OrderDetailScreen(orderId: '$code', detail: detail));
            return;
          }
        } catch (_) {}
      case 2 || 3 || 11:
        Get.to(
          () => PharmacyItemOrderDetailScreen(
            orderId: '$orderId',
            apiOrderId: orderId,
            isDelivery: true,
          ),
        );
        return;
      case 7 || 8 || 9 || 10:
        // Service bookings (laundry, car wash, home cleaning, gas) are listed
        // on the Bookings tab, not on Orders.
        if (Get.isRegistered<HomeController>()) {
          Get.find<HomeController>().selectNavigation(
            HomeController.navBookings,
          );
        }
        return;
    }
    if (Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().selectNavigation(HomeController.navOrders);
    }
  }
}

/// In-app call pushes (data-only): `incoming_call` rings the system call
/// screen, `call_update` stops it. Returns true when [data] was a call push.
///
/// On iOS the ring for a closed app comes from PushKit instead (AppDelegate);
/// the FCM copy is only used while the app is open, and duplicates are
/// skipped by call id.
bool _handleCallPush(Map<String, dynamic> data, {required bool foreground}) {
  switch (data['type']) {
    case 'incoming_call':
      if (GetPlatform.isIOS && !foreground) return true;
      unawaited(CallSystem.showIncoming(data));
      return true;
    case 'call_update':
      if (foreground && Get.isRegistered<CallManager>()) {
        CallManager.to.onCallUpdate(data);
      } else {
        unawaited(CallSystem.onUpdate(data));
      }
      return true;
  }
  return false;
}

/// Pushes received while the app is in the background or closed are shown by
/// the system from their `notification` part. Call pushes have no
/// `notification` part and are handled here (Android full-screen ring).
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  await AppEnvironment.loadForBackground();
  // Awaited: Android may stop this isolate as soon as the handler returns,
  // before the system call screen is shown.
  switch (message.data['type']) {
    case 'incoming_call':
      if (GetPlatform.isIOS) return; // iOS rings through PushKit
      await CallSystem.showIncoming(message.data);
    case 'call_update':
      await CallSystem.onUpdate(message.data);
  }
}
