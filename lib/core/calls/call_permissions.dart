import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../utils/app_fonts.dart';
import '../../utils/toast_helper.dart';

/// Microphone access for calls: a short reason first, then the system prompt;
/// when it was refused for good, a link to the app's settings.
class CallPermissions {
  CallPermissions._();

  static Future<bool> ensureMicrophone() async {
    var status = await Permission.microphone.status;
    if (status.isGranted) return true;

    if (status.isPermanentlyDenied || status.isRestricted) {
      await _askForSettings();
      return false;
    }

    final go = await _dialog(
      title: 'call_mic_title'.tr,
      body: 'call_mic_rationale'.tr,
      confirm: 'call_continue'.tr,
    );
    if (go != true) return false;

    status = await Permission.microphone.request();
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) {
      await _askForSettings();
    } else {
      showAppToast('call_mic_denied'.tr);
    }
    return false;
  }

  static Future<void> _askForSettings() async {
    final open = await _dialog(
      title: 'call_mic_title'.tr,
      body: 'call_mic_denied'.tr,
      confirm: 'call_open_settings'.tr,
    );
    if (open == true) await openAppSettings();
  }

  static Future<bool?> _dialog({
    required String title,
    required String body,
    required String confirm,
  }) => Get.dialog<bool>(
    AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        title,
        style: AppFonts.outfit(
          color: const Color(0xFF2C2520),
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: Text(
        body,
        style: AppFonts.outfit(color: const Color(0xFF7A6A60), fontSize: 14),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back(result: false),
          child: Text(
            'call_not_now'.tr,
            style: AppFonts.outfit(color: const Color(0xFFA59A94)),
          ),
        ),
        TextButton(
          onPressed: () => Get.back(result: true),
          child: Text(
            confirm,
            style: AppFonts.outfit(
              color: const Color(0xFFFF5216),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
