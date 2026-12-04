import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/colors.dart';
import '../core/network/api_exception.dart';
import '../core/storage/session_store.dart';
import '../models/auth_repository.dart';
import '../utils/toast_helper.dart';
import '../views/select_location_screen.dart';

class OtpArgs {
  const OtpArgs({
    required this.countryCode,
    required this.mobile,
    required this.language,
    required this.displayNumber,
    this.name = '',
  });

  /// The name typed on the login screen; saved for a new account.
  final String name;
  final String countryCode;
  final String mobile;
  final String language;
  final String displayNumber;
}

class OtpController extends GetxController {
  late final OtpArgs args;

  final List<TextEditingController> codeControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> focusNodes = List.generate(6, (_) => FocusNode());

  final secondsRemaining = 45.obs;
  final isLoading = false.obs;
  Timer? _timer;

  String get phoneNumber => args.displayNumber;

  AuthRepository get _auth => Get.find<AuthRepository>();
  SessionStore get _session => Get.find<SessionStore>();

  @override
  void onInit() {
    super.onInit();
    args = _readArgs();
    startTimer();
  }

  OtpArgs _readArgs() {
    final raw = Get.arguments;
    if (raw is OtpArgs) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      return OtpArgs(
        countryCode: '+222',
        mobile: raw.replaceAll(RegExp(r'\D'), ''),
        language: 'en',
        displayNumber: raw,
      );
    }
    return const OtpArgs(
      countryCode: '+222',
      mobile: '',
      language: 'en',
      displayNumber: '',
    );
  }

  void startTimer() {
    _timer?.cancel();
    secondsRemaining.value = 45;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (secondsRemaining.value > 0) {
        secondsRemaining.value--;
      } else {
        _timer?.cancel();
      }
    });
  }

  Future<void> resendCode() async {
    if (secondsRemaining.value > 0 || isLoading.value) return;
    if (args.mobile.isEmpty) {
      showAppToast('core_otp_phone_missing'.tr);
      return;
    }

    isLoading.value = true;
    try {
      final message = await _auth.sendOtp(
        countryCode: args.countryCode,
        mobile: args.mobile,
        language: args.language,
      );

      for (final controller in codeControllers) {
        controller.clear();
      }
      focusNodes.first.requestFocus();
      startTimer();
      // Say a new code went out (the server's message can be empty).
      showAppToast(
        message.trim().isEmpty
            ? 'core_otp_resent'.trParams({'number': args.displayNumber})
            : message,
        backgroundColor: AppColors.primaryOrange,
      );
    } on ApiException catch (error) {
      showAppToast(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> verifyOtp() async {
    if (isLoading.value) return;

    final code = codeControllers.map((controller) => controller.text).join();
    if (code.length != 6) {
      showAppToast('core_otp_enter_code'.tr);
      return;
    }
    if (args.mobile.isEmpty) {
      showAppToast('core_otp_phone_missing'.tr);
      return;
    }

    isLoading.value = true;
    try {
      final result = await _auth.verifyOtp(
        countryCode: args.countryCode,
        mobile: args.mobile,
        otp: code,
        language: args.language,
        name: args.name,
      );
      // Keep the country code the customer logged in with when the server's
      // user has none: the profile and the prescription form start from it.
      final user = result.user.copyWith(
        countryCode: result.user.countryCode ?? args.countryCode,
      );
      await _session.saveSession(token: result.token, user: user);
      showAppToast(result.message, backgroundColor: AppColors.primaryOrange);
      Get.to(() => const SelectLocationScreen(isInitialSetup: true));
    } on ApiException catch (error) {
      showAppToast(error.message);
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    for (final node in focusNodes) {
      node.dispose();
    }
    for (final controller in codeControllers) {
      controller.dispose();
    }
    super.onClose();
  }
}
