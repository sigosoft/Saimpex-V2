import 'dart:async';
import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_constants.dart';
import 'call_manager.dart';
import 'call_models.dart';
import 'call_repository.dart';
import 'call_texts.dart';

/// The phone's own call screens: the Android full-screen incoming call and
/// ongoing-call notification (flutter_callkit_incoming, a foreground service
/// of type phoneCall/microphone that keeps a call alive in the background),
/// and CallKit + PushKit on iOS.
///
/// Incoming rings arrive as a data-only FCM push `incoming_call` (Android, and
/// iOS while the app runs) or as a PushKit VoIP push (iOS, app closed; see
/// `ios/Runner/AppDelegate.swift`). `call_update` pushes stop the ringing.
class CallSystem {
  CallSystem._();

  static StreamSubscription<CallEvent?>? _events;

  /// Once, at start-up (main isolate).
  static Future<void> init() async {
    _events ??= FlutterCallkitIncoming.onEvent.listen(_onEvent);
    try {
      await FlutterCallkitIncoming.onBackgroundMessage(
        callSystemBackgroundHandler,
      );
    } catch (error) {
      debugPrint('Call background handler not registered: $error');
    }
    // Opened by tapping Accept while the app was closed.
    unawaited(Future.delayed(const Duration(seconds: 1), resumeAcceptedCall));
  }

  /// Push data `incoming_call` → the system incoming-call screen. Safe in the
  /// background isolate. Ignores a ring for a call that is already shown.
  static Future<void> showIncoming(Map<String, dynamic> data) async {
    final uuid = '${data['uuid'] ?? ''}';
    if (uuid.isEmpty) return;
    try {
      final active = await FlutterCallkitIncoming.activeCalls();
      if (active.any((c) => c.id == uuid)) return;
    } catch (_) {}
    final texts = await CallTexts.load();
    final ring = int.tryParse('${data['ring_timeout'] ?? ''}') ?? 30;
    final name = '${data['caller_name'] ?? ''}'.trim();
    final code = '${data['order_code'] ?? ''}'.trim();
    await FlutterCallkitIncoming.showCallkitIncoming(
      _params(
        id: uuid,
        name: name.isEmpty ? texts.caller : name,
        avatar: ApiConstants.mediaUrl('${data['caller_image'] ?? ''}'),
        handle: code.isEmpty ? '' : texts.order.replaceAll('@code', code),
        durationMs: ring * 1000,
        texts: texts,
        extra: {
          'call_id': '${data['call_id'] ?? ''}',
          'order_id': '${data['order_id'] ?? ''}',
          'order_code': code,
          'caller_image': '${data['caller_image'] ?? ''}',
        },
      ),
    );
  }

  /// Push data `call_update`: stop the ringing once the call is no longer
  /// ringing (cancelled, missed, answered on another device...).
  ///
  /// The server sends `answered` to every device of the account, the one that
  /// accepted included. That one keeps its call; any other phone still
  /// ringing for it stops, without a missed-call notice.
  static Future<void> onUpdate(Map<String, dynamic> data) async {
    final uuid = '${data['uuid'] ?? ''}';
    final status = '${data['status'] ?? ''}';
    if (uuid.isEmpty || status == 'ringing') return;
    try {
      if (status == 'answered') {
        final calls = await FlutterCallkitIncoming.activeCalls();
        final here = calls.where((c) => c.id == uuid);
        // Not shown on this phone, or accepted here: nothing to stop.
        if (here.isEmpty || here.any((c) => c.isAccepted)) return;
      }
      await FlutterCallkitIncoming.endCall(uuid);
    } catch (_) {}
  }

  /// Outgoing or accepted call in the system UI (ongoing-call notification /
  /// CallKit), so it survives the app going to the background.
  static Future<void> startOngoing(CallInfo call, String name) async {
    if (call.uuid.isEmpty) return;
    final texts = await CallTexts.load();
    try {
      if (call.outgoing) {
        await FlutterCallkitIncoming.startCall(
          _params(
            id: call.uuid,
            name: name,
            avatar: ApiConstants.mediaUrl(call.otherImage),
            handle: call.orderCode.isEmpty
                ? ''
                : texts.order.replaceAll('@code', call.orderCode),
            durationMs: call.ringTimeout * 1000,
            texts: texts,
            extra: {'call_id': '${call.id}'},
          ),
        );
      }
    } catch (error) {
      debugPrint('System call UI not started: $error');
    }
  }

  static Future<void> connected(String uuid) async {
    if (uuid.isEmpty) return;
    try {
      await FlutterCallkitIncoming.setCallConnected(uuid);
    } catch (_) {}
  }

  static Future<void> end(String uuid) async {
    if (uuid.isEmpty) return;
    try {
      await FlutterCallkitIncoming.endCall(uuid);
    } catch (_) {}
  }

  /// iOS: sends this device's PushKit token so the server can ring it while
  /// the app is closed. Call after login and when iOS rotates the token.
  static Future<void> syncVoipToken() async {
    if (!Platform.isIOS) return;
    try {
      final token = await FlutterCallkitIncoming.getDevicePushTokenVoIP();
      if (token != null && token.isNotEmpty) {
        await CallRepository.instance.saveVoipToken(token);
      }
    } catch (error) {
      debugPrint('VoIP token not saved: $error');
    }
  }

  /// Before logout: this account stops ringing on this iPhone.
  static Future<void> clearVoipToken() async {
    if (!Platform.isIOS) return;
    try {
      await CallRepository.instance.saveVoipToken('');
    } catch (_) {}
  }

  /// An accepted call left in the system UI (Accept tapped while the app was
  /// closed, which launched it): join it now.
  ///
  /// The system list can also hold an old accepted call (the app was killed
  /// or updated mid-call). Joining that one only flashed "Call ended", so the
  /// server is asked first and a call that is no longer ringing is cleared
  /// quietly.
  static Future<void> resumeAcceptedCall() async {
    try {
      final calls = await FlutterCallkitIncoming.activeCalls();
      for (final c in calls.where((c) => c.isAccepted)) {
        final callId = int.tryParse('${c.extra?['call_id'] ?? ''}');
        if (callId == null || !await _stillRinging(callId)) {
          await end(c.id);
          continue;
        }
        await CallManager.to.acceptFromSystem(c);
        return;
      }
    } catch (_) {}
  }

  /// True when the server still has [callId] waiting for an answer. On a
  /// network error the call is tried anyway: accepting reports a real end.
  static Future<bool> _stillRinging(int callId) async {
    try {
      return (await CallRepository.instance.show(callId)).isRinging;
    } on CallApiException {
      return false;
    } catch (_) {
      return true;
    }
  }

  static void _onEvent(CallEvent? event) {
    switch (event) {
      case CallEventActionCallAccept(:final callKitParams):
        unawaited(CallManager.to.acceptFromSystem(callKitParams));
      case CallEventActionCallDecline(:final callKitParams):
        unawaited(CallManager.to.declineFromSystem(callKitParams));
      case CallEventActionCallEnded(:final callKitParams):
        unawaited(CallManager.to.endedFromSystem(callKitParams.id));
      case CallEventActionCallToggleMute(:final isMuted):
        CallManager.to.setMuted(isMuted);
      case CallEventActionDidUpdateDevicePushTokenVoip():
        unawaited(syncVoipToken());
      default:
        break;
    }
  }

  static CallKitParams _params({
    required String id,
    required String name,
    required String? avatar,
    required String handle,
    required int durationMs,
    required CallTexts texts,
    required Map<String, dynamic> extra,
  }) => CallKitParams(
    id: id,
    nameCaller: name,
    appName: 'SAIMPEX',
    avatar: avatar,
    handle: handle,
    type: 0, // audio
    duration: durationMs,
    extra: extra,
    missedCallNotification: NotificationParams(
      showNotification: true,
      isShowCallback: false,
      subtitle: texts.missed,
    ),
    android: AndroidParams(
      isCustomNotification: true,
      isShowLogo: false,
      isShowCallID: false,
      ringtonePath: 'system_ringtone_default',
      backgroundColor: '#FF5216',
      actionColor: '#00B25C',
      textColor: '#ffffff',
      incomingCallNotificationChannelName: 'Incoming calls',
      missedCallNotificationChannelName: 'Missed calls',
      isShowFullLockedScreen: true,
      isImportant: true,
      textAccept: texts.accept,
      textDecline: texts.decline,
    ),
    ios: const IOSParams(
      handleType: 'generic',
      supportsVideo: false,
      maximumCallGroups: 1,
      maximumCallsPerCallGroup: 1,
      audioSessionMode: 'voiceChat',
      audioSessionActive: true,
      configureAudioSession: true,
      supportsDTMF: false,
      supportsHolding: false,
      supportsGrouping: false,
      supportsUngrouping: false,
      includesCallsInRecents: false,
      ringtonePath: 'system_ringtone_default',
    ),
  );
}

/// System call actions while the app is closed (Decline on the lock screen).
@pragma('vm:entry-point')
Future<void> callSystemBackgroundHandler(CallEvent event) async {
  if (event is! CallEventActionCallDecline) return;
  final id = int.tryParse('${event.callKitParams.extra?['call_id'] ?? ''}');
  if (id == null) return;
  try {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    if (token == null || token.isEmpty) return;
    await Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    ).post(ApiConstants.callAction(id, 'reject'));
  } catch (_) {
    // The server marks it missed after the ring time.
  }
}
