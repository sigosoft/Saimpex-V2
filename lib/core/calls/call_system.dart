import 'dart:async';
import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/app_environment.dart';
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
    // A late ring (slow push, cold start) for a call already answered,
    // declined or ended elsewhere.
    if (await isOver(uuid)) return;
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
    // The update may have landed while the ring was being shown.
    if (await isOver(uuid)) {
      try {
        await FlutterCallkitIncoming.endCall(uuid);
      } catch (_) {}
    }
  }

  /// Push data `call_update`: stop the ringing once the call is no longer
  /// ringing (cancelled, missed, declined, answered on another phone of the
  /// same account). The server also sends it to the phone that acted.
  static Future<void> onUpdate(Map<String, dynamic> data) async {
    final uuid = '${data['uuid'] ?? ''}';
    final status = '${data['status'] ?? ''}';
    if (uuid.isEmpty || status.isEmpty || status == 'ringing') return;
    await _markOver(uuid);
    if (status == 'answered' && !await _ringingHere(uuid)) return;
    // endCall closes the ring without a missed-call notification.
    try {
      await FlutterCallkitIncoming.endCall(uuid);
    } catch (_) {}
  }

  /// True only while this phone still rings for the call. A call this phone
  /// accepted or placed is marked accepted by the plugin and is never ended
  /// by another phone's answer.
  static Future<bool> _ringingHere(String uuid) async {
    try {
      final active = await FlutterCallkitIncoming.activeCalls();
      return active.any((c) => c.id == uuid && !c.isAccepted);
    } catch (_) {
      return false; // unsure: never end a call that may be live here
    }
  }

  static const _overKey = 'calls_over_uuids';

  /// Calls that stopped ringing, shared with the background isolate, so a
  /// ring push arriving late is not shown.
  static Future<void> _markOver(String uuid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final list = prefs.getStringList(_overKey) ?? <String>[];
      if (list.contains(uuid)) return;
      list.add(uuid);
      await prefs.setStringList(
        _overKey,
        list.length > 20 ? list.sublist(list.length - 20) : list,
      );
    } catch (_) {}
  }

  /// True once a call_update ended this call here: its ring was closed by
  /// the app, so the plugin's Decline event for it is not the user's.
  static Future<bool> isOver(String uuid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      return (prefs.getStringList(_overKey) ?? const []).contains(uuid);
    } catch (_) {
      return false;
    }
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

  /// Android: Telecom owns the audio route of the call, so the speaker is
  /// switched through it. False when the call is not in Telecom (or on iOS):
  /// then the caller switches the speaker in Agora.
  static Future<bool> setSpeaker(String uuid, bool on) async {
    if (!Platform.isAndroid || uuid.isEmpty) return false;
    try {
      return await FlutterCallkitIncoming.setAudioRoute(uuid, speaker: on);
    } catch (error) {
      debugPrint('Speaker not switched by Telecom: $error');
      return false;
    }
  }

  /// Android: whether Telecom has the call on the loudspeaker; null when the
  /// call is not in Telecom.
  static Future<bool?> speakerOn(String uuid) async {
    if (!Platform.isAndroid || uuid.isEmpty) return null;
    try {
      return await FlutterCallkitIncoming.isSpeakerOn(uuid);
    } catch (_) {
      return null;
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
  /// Only a call the server still has ringing is joined. An accepted entry
  /// can be left over from an earlier call (app closed mid-call); joining it
  /// would block the real Accept, which the app then refuses as "busy". Only
  /// an entry the server has finished is closed: "answered" is usually the
  /// call this very Accept is joining.
  static Future<void> resumeAcceptedCall() async {
    // A call already live (Accept reached the app first): show its screen.
    CallManager.to.showScreenIfLive();
    try {
      final calls = await FlutterCallkitIncoming.activeCalls();
      for (final c in calls) {
        if (!c.isAccepted) continue;
        // Accept already reached the app (event path): that call is ours.
        if (CallManager.to.busy) return CallManager.to.showScreenIfLive();
        final status = await _serverStatus(c);
        if (CallManager.to.busy) {
          return CallManager.to.showScreenIfLive(); // joined meanwhile
        }
        if (status == null) continue; // offline: leave it alone
        if (status == 'ringing') {
          await CallManager.to.acceptFromSystem(c);
          return;
        }
        // "answered" is the call this Accept is joining (its event is on the
        // way) or one another phone took: never close it from here.
        if (status == 'answered') continue;
        // Over on the server: close the stale entry on this phone only.
        await _markOver(c.id);
        if (CallManager.to.busy) return;
        await end(c.id);
      }
    } catch (_) {}
  }

  /// The server's status for [c]: "gone" when the server refuses to show it,
  /// null when it can't be asked. Always asks the server: this phone's
  /// "over" list also holds calls that were only answered.
  static Future<String?> _serverStatus(CallKitParams c) async {
    final callId = int.tryParse('${c.extra?['call_id'] ?? ''}');
    if (callId == null) return 'gone';
    try {
      final fresh = await CallRepository.instance.show(callId);
      return fresh.status;
    } on CallApiException {
      return 'gone';
    } catch (_) {
      return null;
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
  // Ring closed by a call_update (answered on another phone, cancelled...).
  if (await CallSystem.isOver(event.callKitParams.id)) return;
  final id = int.tryParse('${event.callKitParams.extra?['call_id'] ?? ''}');
  if (id == null) return;
  try {
    if (!await AppEnvironment.loadForBackground()) return;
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
