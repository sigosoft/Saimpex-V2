import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/calls/call_manager.dart';
import '../../core/network/api_constants.dart';
import '../../utils/app_fonts.dart';

/// Outgoing (ringing), connecting and in-call screen for calls with the
/// driver. Incoming rings use the phone's own call screen (CallKit / full
/// screen notification) and open this one once accepted.
///
/// No Figma frame exists for it: built in the app's style (brand orange,
/// Outfit) and noted in docs/HANDOVER.md. Shows the other person's name and
/// photo only, never a phone number.
class CallScreen extends StatefulWidget {
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  final _manager = CallManager.to;

  static const _bg = Color(0xFF2C2520);
  static const _orange = Color(0xFFFF5216);
  static const _red = Color(0xFFEF4444);

  @override
  void initState() {
    super.initState();
    _manager.screenOpen = true;
  }

  @override
  void dispose() {
    _manager.screenOpen = false;
    super.dispose();
  }

  Future<void> _onBack() async {
    if (!_manager.busy) {
      Get.back();
      return;
    }
    final end = await Get.dialog<bool>(
      AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'call_end_confirm'.tr,
          style: AppFonts.outfit(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text(
              'call_cancel'.tr,
              style: AppFonts.outfit(color: const Color(0xFFA59A94)),
            ),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text(
              'call_end_confirm_yes'.tr,
              style: AppFonts.outfit(color: _red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (end == true) await _manager.hangUp();
  }

  String _statusLine(CallPhase phase) {
    switch (phase) {
      case CallPhase.outgoing:
        return _manager.call.value == null
            ? 'call_calling'.tr
            : 'call_ringing'.tr;
      case CallPhase.connecting:
        return 'call_connecting'.tr;
      case CallPhase.reconnecting:
        return 'call_reconnecting'.tr;
      case CallPhase.active:
        final s = _manager.seconds.value;
        final mm = (s ~/ 60).toString().padLeft(2, '0');
        final ss = (s % 60).toString().padLeft(2, '0');
        return '$mm:$ss';
      case CallPhase.ended:
      case CallPhase.idle:
        return _manager.endMessage.value.isEmpty
            ? 'call_ended'.tr
            : _manager.endMessage.value;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Obx(() {
            final phase = _manager.phase.value;
            final live = phase != CallPhase.ended && phase != CallPhase.idle;
            final orderCode = _manager.call.value?.orderCode ?? '';
            return Column(
              children: [
                const SizedBox(height: 48),
                _avatar(),
                const SizedBox(height: 20),
                Text(
                  _manager.displayName.isEmpty
                      ? 'call_your_driver'.tr
                      : _manager.displayName,
                  textAlign: TextAlign.center,
                  style: AppFonts.outfit(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  [
                    'call_your_driver'.tr,
                    if (orderCode.isNotEmpty)
                      'call_order'.trParams({'code': orderCode}),
                  ].join(' · '),
                  style: AppFonts.outfit(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _statusLine(phase),
                  style: AppFonts.outfit(
                    color: phase == CallPhase.ended
                        ? const Color(0xFFFFB199)
                        : Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (live && _manager.poorNetwork.value) ...[
                  const SizedBox(height: 10),
                  _quality(),
                ],
                const Spacer(),
                if (live) _controls(phase),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'call_privacy_note'.tr,
                    textAlign: TextAlign.center,
                    style: AppFonts.outfit(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _avatar() {
    final url = ApiConstants.mediaUrl(_manager.displayImage);
    final name = _manager.displayName;
    final initial = name.isEmpty ? '' : name.characters.first.toUpperCase();
    final fallback = Container(
      width: 112,
      height: 112,
      color: _orange,
      alignment: Alignment.center,
      child: initial.isEmpty
          ? const Icon(Icons.person_rounded, color: Colors.white, size: 56)
          : Text(
              initial,
              style: AppFonts.outfit(
                color: Colors.white,
                fontSize: 44,
                fontWeight: FontWeight.w700,
              ),
            ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _orange.withValues(alpha: 0.5), width: 3),
      ),
      child: ClipOval(
        child: url == null
            ? fallback
            : Image.network(
                url,
                width: 112,
                height: 112,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }

  Widget _quality() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.signal_cellular_alt_1_bar_rounded,
          color: Color(0xFFFFAE00),
          size: 16,
        ),
        const SizedBox(width: 6),
        Text(
          'call_poor_connection'.tr,
          style: AppFonts.outfit(color: const Color(0xFFFFAE00), fontSize: 12),
        ),
      ],
    ),
  );

  Widget _controls(CallPhase phase) {
    final inCall = phase == CallPhase.active || phase == CallPhase.reconnecting;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        if (inCall)
          _round(
            icon: _manager.muted.value
                ? Icons.mic_off_rounded
                : Icons.mic_rounded,
            label: 'call_mute'.tr,
            selected: _manager.muted.value,
            onTap: _manager.toggleMute,
          ),
        _round(
          icon: Icons.call_end_rounded,
          label: 'call_end'.tr,
          color: _red,
          big: true,
          onTap: _manager.hangUp,
        ),
        _round(
          icon: _manager.speaker.value
              ? Icons.volume_up_rounded
              : Icons.volume_down_rounded,
          label: 'call_speaker'.tr,
          selected: _manager.speaker.value,
          onTap: _manager.toggleSpeaker,
        ),
      ],
    );
  }

  Widget _round({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
    bool selected = false,
    bool big = false,
  }) {
    final size = big ? 72.0 : 60.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color:
              color ??
              (selected ? Colors.white : Colors.white.withValues(alpha: 0.14)),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                color: color != null
                    ? Colors.white
                    : (selected ? _bg : Colors.white),
                size: big ? 32 : 26,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: AppFonts.outfit(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}
