import 'dart:async';
import 'dart:io' show Platform;

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';
import 'package:get/get.dart';

import '../../utils/toast_helper.dart';
import '../../views/call/call_screen.dart';
import 'call_models.dart';
import 'call_permissions.dart';
import 'call_repository.dart';
import 'call_system.dart';

enum CallPhase { idle, outgoing, connecting, active, reconnecting, ended }

/// The one call in progress: API calls, the Agora voice channel, timers and
/// the state the call screen shows. Only one call at a time.
///
/// Exit paths all end in [_finish], which leaves the channel, releases the
/// engine, closes the system call UI and stops every timer. If the app is
/// killed mid-call the server sweep marks the call dropped (no heartbeat).
class CallManager extends GetxController {
  static CallManager get to => Get.isRegistered<CallManager>()
      ? Get.find<CallManager>()
      : Get.put(CallManager(), permanent: true);

  final phase = CallPhase.idle.obs;
  final call = Rxn<CallInfo>();
  final muted = false.obs;
  final speaker = false.obs;
  final seconds = 0.obs;
  final poorNetwork = false.obs;

  /// Shown under the name: "Call ended", "User is busy", "No answer"…
  final endMessage = ''.obs;

  /// Name and photo to show before the server answers (outgoing).
  String _pendingName = '';
  String _pendingImage = '';

  RtcEngine? _engine;
  bool _starting = false;
  int? _acceptingId;
  bool _remoteJoined = false;
  bool screenOpen = false;
  Timer? _ringTimer;
  Timer? _pollTimer;
  Timer? _durationTimer;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  Timer? _closeTimer;

  CallRepository get _repo => CallRepository.instance;

  bool get busy =>
      phase.value != CallPhase.idle && phase.value != CallPhase.ended;

  String get displayName {
    final name = call.value?.otherName ?? '';
    return name.isNotEmpty ? name : _pendingName;
  }

  String get displayImage {
    final image = call.value?.otherImage ?? '';
    return image.isNotEmpty ? image : _pendingImage;
  }

  // ------------------------------------------------------------ outgoing

  /// The Call button. [name] / [image]: what the screen already shows of the
  /// driver, used until the server answers.
  Future<void> startOutgoing({
    required int orderId,
    String name = '',
    String image = '',
  }) async {
    if (_starting) return; // double tap
    if (busy) {
      if (!screenOpen) _openScreen();
      showAppToast('call_already_in_call'.tr);
      return;
    }
    _starting = true;
    try {
      if (!await CallPermissions.ensureMicrophone()) return;
      _reset();
      _pendingName = name;
      _pendingImage = image;
      phase.value = CallPhase.outgoing;
      _openScreen();

      final result = await _repo.initiate(orderId);
      if (phase.value != CallPhase.outgoing) {
        // Hung up while the request was on its way.
        unawaited(_quiet(() => _repo.cancel(result.call.id)));
        return;
      }
      call.value = result.call;
      await _join(result.agora);
      unawaited(CallSystem.startOngoing(result.call, displayName));
      _ringTimer = Timer(
        Duration(seconds: result.call.ringTimeout),
        _onNoAnswer,
      );
      _pollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => _pollOutgoing(),
      );
    } on CallApiException catch (error) {
      _finish(_refusalText(error));
    } catch (error) {
      debugPrint('Call start failed: $error');
      _finish('call_failed'.tr);
    } finally {
      _starting = false;
    }
  }

  Future<void> _pollOutgoing() async {
    final current = call.value;
    if (current == null || phase.value != CallPhase.outgoing) return;
    try {
      final fresh = await _repo.show(current.id);
      if (phase.value != CallPhase.outgoing || call.value?.id != fresh.id) {
        return;
      }
      call.value = fresh;
      if (!fresh.isLive) _finish(_statusText(fresh.status));
    } catch (_) {
      // Next poll; the ring timer still ends it.
    }
  }

  Future<void> _onNoAnswer() async {
    final current = call.value;
    if (phase.value != CallPhase.outgoing || current == null) return;
    unawaited(_quiet(() => _repo.cancel(current.id, noAnswer: true)));
    _finish('call_no_answer'.tr);
  }

  // ------------------------------------------------------------ incoming

  /// Accept tapped on the system incoming-call screen.
  Future<void> acceptFromSystem(CallKitParams params) async {
    final callId = int.tryParse('${params.extra?['call_id'] ?? ''}');
    if (callId == null) return;
    // The same call again (accept event and launch resume both fire when
    // Accept opened the app): only bring the screen back.
    if (_acceptingId == callId || (call.value?.id == callId && busy)) {
      if (!screenOpen) _openScreen();
      return;
    }
    if (busy || _starting) {
      // Already on another call: refuse this one as busy.
      unawaited(_quiet(() => _repo.reject(callId, busy: true)));
      await CallSystem.end(params.id);
      return;
    }
    _starting = true;
    _acceptingId = callId;
    try {
      _reset();
      _pendingName = params.nameCaller ?? '';
      _pendingImage = '${params.extra?['caller_image'] ?? ''}';
      phase.value = CallPhase.connecting;
      _openScreen();
      if (!await CallPermissions.ensureMicrophone()) {
        unawaited(_quiet(() => _repo.reject(callId)));
        _finish('call_ended'.tr);
        await CallSystem.end(params.id);
        return;
      }
      final result = await _repo.accept(callId);
      call.value = result.call;
      await _join(result.agora);
    } on CallApiException catch (error) {
      await CallSystem.end(params.id);
      _finish(
        error.call != null ? _statusText(error.call!.status) : error.message,
      );
    } catch (error) {
      debugPrint('Call accept failed: $error');
      await CallSystem.end(params.id);
      _finish('call_failed'.tr);
    } finally {
      _starting = false;
      _acceptingId = null;
    }
  }

  /// Decline tapped on the system incoming-call screen (app running).
  Future<void> declineFromSystem(CallKitParams params) async {
    final callId = int.tryParse('${params.extra?['call_id'] ?? ''}');
    if (callId == null) return;
    // Ring closed by a call_update (answered on another phone, cancelled...).
    if (await CallSystem.isOver(params.id)) return;
    await _quiet(() => _repo.reject(callId));
  }

  /// The call was ended from the system UI (notification button, CallKit).
  Future<void> endedFromSystem(String uuid) async {
    final current = call.value;
    if (current == null || current.uuid != uuid || !busy) return;
    await hangUp(fromSystem: true);
  }

  /// Foreground `call_update` push.
  void onCallUpdate(Map<String, dynamic> data) {
    final current = call.value;
    final id = int.tryParse('${data['call_id'] ?? ''}');
    final status = '${data['status'] ?? ''}';
    final mine = current != null && id == current.id && busy;
    final accepting = id != null && id == _acceptingId;
    // "answered" for the call on this phone: it is ours, keep it.
    if (status == 'answered' && (mine || accepting)) return;
    unawaited(CallSystem.onUpdate(data));
    if (!mine || status == 'ringing' || status == 'answered') return;
    _finish(_statusText(status));
  }

  // ------------------------------------------------------------ controls

  Future<void> hangUp({bool fromSystem = false}) async {
    final current = call.value;
    final wasPhase = phase.value;
    if (!busy) return;
    if (current != null && current.id > 0) {
      if (wasPhase == CallPhase.outgoing && !_remoteJoined) {
        unawaited(_quiet(() => _repo.cancel(current.id)));
      } else {
        unawaited(_quiet(() => _repo.end(current.id)));
      }
    } else {
      // Still waiting for initiate: startOutgoing cancels once it returns.
    }
    _finish('call_ended'.tr, systemAlreadyEnded: fromSystem);
  }

  Future<void> toggleMute() async => setMuted(!muted.value);

  void setMuted(bool value) {
    muted.value = value;
    unawaited(_engine?.muteLocalAudioStream(value));
  }

  Future<void> toggleSpeaker() async {
    final value = !speaker.value;
    speaker.value = value;
    // Android: the call is a Telecom call, which owns the audio route and
    // overrides Agora's speaker switch, so ask Telecom. Agora only when the
    // call is not in Telecom (permission missing) or on iOS.
    if (await CallSystem.setSpeaker(call.value?.uuid ?? '', value)) return;
    try {
      await _engine?.setEnableSpeakerphone(value);
    } catch (_) {}
  }

  /// The route changed (button, headset, Bluetooth). On Android Telecom's
  /// route is the real one; it settles a moment after Agora reports.
  Future<void> _syncSpeaker(int routing) async {
    final uuid = call.value?.uuid ?? '';
    if (Platform.isAndroid && uuid.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final telecom = await CallSystem.speakerOn(uuid);
      if (telecom != null) {
        speaker.value = telecom;
        return;
      }
    }
    speaker.value = routing == 3; // speakerphone
  }

  // ------------------------------------------------------------ Agora

  Future<void> _join(AgoraJoin join) async {
    final engine = createAgoraRtcEngine();
    _engine = engine;
    await engine.initialize(
      RtcEngineContext(
        appId: join.appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ),
    );
    engine.registerEventHandler(
      RtcEngineEventHandler(
        onUserJoined: (connection, remoteUid, elapsed) => _onRemoteJoined(),
        onUserOffline: (connection, remoteUid, reason) {
          if (reason == UserOfflineReasonType.userOfflineDropped) {
            _startReconnecting();
          } else {
            // The other person hung up; the server push says so too.
            _finish('call_ended'.tr);
          }
        },
        onConnectionStateChanged: (connection, state, reason) {
          switch (state) {
            case ConnectionStateType.connectionStateReconnecting:
              _startReconnecting();
            case ConnectionStateType.connectionStateConnected:
              if (phase.value == CallPhase.reconnecting && _remoteJoined) {
                _stopReconnecting();
              }
            case ConnectionStateType.connectionStateFailed:
              _endForNetwork();
            default:
              break;
          }
        },
        onRejoinChannelSuccess: (connection, elapsed) {
          if (_remoteJoined) _stopReconnecting();
        },
        onTokenPrivilegeWillExpire: (connection, token) => _refreshToken(),
        onRequestToken: (connection) => _refreshToken(),
        onNetworkQuality: (connection, remoteUid, tx, rx) {
          if (remoteUid != 0) return; // 0 = this phone
          final worst = tx.index > rx.index ? tx.index : rx.index;
          // 3 poor, 4 bad, 5 very bad, 6 down; 0 unknown.
          poorNetwork.value = worst >= QualityType.qualityPoor.index;
        },
        onAudioRoutingChanged: (routing) => unawaited(_syncSpeaker(routing)),
        onError: (err, msg) => debugPrint('Agora error $err'),
      ),
    );
    await engine.enableAudio();
    await engine.disableVideo();
    await engine.setDefaultAudioRouteToSpeakerphone(false);
    await engine.joinChannel(
      token: join.token,
      channelId: join.channel,
      uid: join.uid,
      options: const ChannelMediaOptions(
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileCommunication,
        publishMicrophoneTrack: true,
        autoSubscribeAudio: true,
      ),
    );
  }

  void _onRemoteJoined() {
    _remoteJoined = true;
    showScreenIfLive();
    _ringTimer?.cancel();
    _pollTimer?.cancel();
    _stopReconnecting();
    if (phase.value == CallPhase.active) return;
    phase.value = CallPhase.active;
    final current = call.value;
    if (current != null) unawaited(CallSystem.connected(current.uuid));
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => seconds.value++,
    );
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _heartbeat(),
    );
  }

  Future<void> _heartbeat() async {
    final current = call.value;
    if (current == null || !busy) return;
    try {
      final fresh = await _repo.heartbeat(current.id);
      if (!fresh.isLive && busy) _finish(_statusText(fresh.status));
    } catch (_) {
      // Offline: the reconnect timer decides.
    }
  }

  Future<void> _refreshToken() async {
    final current = call.value;
    if (current == null) return;
    try {
      final token = await _repo.refreshToken(current.id);
      await _engine?.renewToken(token);
    } on CallApiException catch (error) {
      // Order closed or driver changed: the server no longer allows this call.
      _finish(
        error.call != null ? _statusText(error.call!.status) : 'call_ended'.tr,
      );
    } catch (_) {}
  }

  void _startReconnecting() {
    if (!busy || phase.value == CallPhase.outgoing) return;
    if (phase.value != CallPhase.reconnecting) {
      phase.value = CallPhase.reconnecting;
    }
    _reconnectTimer ??= Timer(const Duration(seconds: 45), _endForNetwork);
  }

  void _stopReconnecting() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    if (phase.value == CallPhase.reconnecting) phase.value = CallPhase.active;
  }

  void _endForNetwork() {
    final current = call.value;
    if (!busy) return;
    if (current != null && current.id > 0) {
      unawaited(_quiet(() => _repo.end(current.id, reason: 'network')));
    }
    _finish('call_poor_connection'.tr);
  }

  // ------------------------------------------------------------ end

  void _finish(String message, {bool systemAlreadyEnded = false}) {
    if (phase.value == CallPhase.ended || phase.value == CallPhase.idle) {
      return;
    }
    endMessage.value = message;
    phase.value = CallPhase.ended;
    _stopTimers();
    unawaited(_releaseEngine());
    final uuid = call.value?.uuid ?? '';
    if (!systemAlreadyEnded) unawaited(CallSystem.end(uuid));
    _closeTimer = Timer(const Duration(seconds: 2), () {
      if (phase.value != CallPhase.ended) return;
      phase.value = CallPhase.idle;
      if (screenOpen) Get.back();
    });
  }

  Future<void> _releaseEngine() async {
    final engine = _engine;
    _engine = null;
    if (engine == null) return;
    try {
      await engine.leaveChannel();
    } catch (_) {}
    try {
      await engine.release();
    } catch (_) {}
  }

  void _stopTimers() {
    for (final t in [
      _ringTimer,
      _pollTimer,
      _durationTimer,
      _heartbeatTimer,
      _reconnectTimer,
    ]) {
      t?.cancel();
    }
    _reconnectTimer = null;
  }

  void _reset() {
    _stopTimers();
    _closeTimer?.cancel();
    call.value = null;
    muted.value = false;
    speaker.value = false;
    seconds.value = 0;
    poorNetwork.value = false;
    endMessage.value = '';
    _remoteJoined = false;
    _pendingName = '';
    _pendingImage = '';
  }

  /// Brings the call screen back when a call is live but no screen shows it
  /// (Accept opened the app and its start-up navigation replaced the screen).
  void showScreenIfLive() {
    if (busy && !screenOpen) _openScreen();
  }

  void _openScreen() {
    if (screenOpen) return;
    Get.to(() => const CallScreen(), fullscreenDialog: true);
  }

  String _statusText(String status) => switch (status) {
    'rejected' => 'call_declined'.tr,
    'busy' => 'call_user_busy'.tr,
    'missed' => 'call_no_answer'.tr,
    'failed' => 'call_failed'.tr,
    'dropped' => 'call_poor_connection'.tr,
    _ => 'call_ended'.tr,
  };

  String _refusalText(CallApiException error) => switch (error.code) {
    'user_busy' => 'call_user_busy'.tr,
    'already_in_call' => 'call_already_in_call'.tr,
    _ => error.message,
  };

  static Future<void> _quiet(Future<Object?> Function() action) async {
    try {
      await action();
    } catch (_) {}
  }

  @override
  void onClose() {
    _stopTimers();
    unawaited(_releaseEngine());
    super.onClose();
  }
}
