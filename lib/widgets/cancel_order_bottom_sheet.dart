import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/network/api_exception.dart';
import '../models/order_repository.dart';
import '../utils/api_language.dart';
import '../utils/toast_helper.dart';
import '../views/order_cancelled_success_screen.dart';

import '../utils/app_fonts.dart';

/// [orderId] is the order code shown to the customer; [apiOrderId] is the
/// numeric id the cancel API needs. Without [onConfirm] the sheet cancels
/// [apiOrderId] itself. The success screen only opens once the cancel succeeds.
void showCancelOrderBottomSheet(
  BuildContext context, {
  Future<bool> Function(String reason)? onConfirm,
  String? orderId,
  int? apiOrderId,
  VoidCallback? onCancelled,
  // Passed to the success screen: whether a refund is due (null = unknown).
  bool? paid,
}) {
  int selectedReasonIndex = -1;
  var cancelling = false;
  final otherController = TextEditingController();
  const cancelReasons = [
    'core_cancel_reason_changed_mind',
    'core_cancel_reason_better_price',
    'core_cancel_reason_wait_too_long',
    'core_cancel_reason_other',
  ];
  // What is saved with the cancellation (read by Admin and shown back in
  // the app's language by cancelReasonLabel); "Other" sends the typed text.
  const reasonTexts = [
    'Changed my mind',
    'Found a better price',
    'Wait time too long',
    '',
  ];
  const otherIndex = 3;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

          return Padding(
            // Lifts the sheet above the keyboard while typing the reason.
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFE8DC),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFFFF5216),
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFFDF9F0),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                        decoration: const BoxDecoration(
                          color: Color.fromARGB(255, 251, 249, 248),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(32),
                          ),
                        ),
                        child: Text(
                          'core_cancel_order_title'.tr,
                          textAlign: TextAlign.center,
                          style: AppFonts.outfit(
                            color: const Color(0xFFFF5216),
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: Color(0xFFF4F0E8),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          18,
                          20,
                          16 + bottomPad,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                'core_cancel_order_confirm'.tr,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF1A1A1A),
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(
                                'core_cancel_order_reason_hint'.tr,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF9A8A84),
                                  fontSize: 12.5,
                                  height: 1.4,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: cancelReasons.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final isSelected = selectedReasonIndex == index;
                                return GestureDetector(
                                  onTap: () {
                                    setModalState(() {
                                      selectedReasonIndex = index;
                                    });
                                  },
                                  child: Container(
                                    height: 52,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(26),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            cancelReasons[index].tr,
                                            style: AppFonts.outfit(
                                              color: const Color(0xFF626465),
                                              fontSize: 14,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          width: 22,
                                          height: 22,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: isSelected
                                                  ? const Color(0xFFFF5216)
                                                  : const Color(0xFF8A7264),
                                              width: 1.4,
                                            ),
                                          ),
                                          padding: const EdgeInsets.all(4),
                                          child: isSelected
                                              ? Container(
                                                  decoration:
                                                      const BoxDecoration(
                                                        color: Color(
                                                          0xFFFF5216,
                                                        ),
                                                        shape: BoxShape.circle,
                                                      ),
                                                )
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (selectedReasonIndex == otherIndex) ...[
                              const SizedBox(height: 12),
                              TextField(
                                controller: otherController,
                                maxLength: 255,
                                maxLines: 3,
                                minLines: 2,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                style: AppFonts.outfit(
                                  color: const Color(0xFF2C2520),
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'core_cancel_other_hint'.tr,
                                  hintStyle: AppFonts.outfit(
                                    color: const Color(0xFFA59A94),
                                    fontSize: 13,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: GestureDetector(
                                    onTap: () => Navigator.pop(context),
                                    child: Container(
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: const Color.fromARGB(
                                          255,
                                          238,
                                          233,
                                          224,
                                        ),
                                        borderRadius: BorderRadius.circular(25),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        'core_cancel_no'.tr,
                                        style: AppFonts.outfit(
                                          color: const Color(0xFF1B1B1B),
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 6,
                                  child: Builder(
                                    builder: (context) {
                                      final canConfirm =
                                          selectedReasonIndex >= 0;
                                      return GestureDetector(
                                        onTap: () async {
                                          if (cancelling) return;
                                          if (!canConfirm) {
                                            Get.snackbar(
                                              '',
                                              'core_cancel_select_reason'.tr,
                                              titleText:
                                                  const SizedBox.shrink(),
                                              messageText: Text(
                                                'core_cancel_select_reason'.tr,
                                                style: AppFonts.outfit(
                                                  color: Colors.white,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              snackPosition: SnackPosition.TOP,
                                              backgroundColor: const Color(
                                                0xFF2C2520,
                                              ),
                                              margin: const EdgeInsets.all(16),
                                              borderRadius: 12,
                                              duration: const Duration(
                                                seconds: 2,
                                              ),
                                            );
                                            return;
                                          }
                                          final reason =
                                              selectedReasonIndex == otherIndex
                                              ? otherController.text.trim()
                                              : reasonTexts[selectedReasonIndex];
                                          // "Other" needs a few words.
                                          if (reason.isEmpty) {
                                            showAppToast(
                                              'core_cancel_other_required'.tr,
                                              backgroundColor: const Color(
                                                0xFFEF4444,
                                              ),
                                            );
                                            return;
                                          }
                                          setModalState(
                                            () => cancelling = true,
                                          );
                                          // The reason as the customer read
                                          // it (#177).
                                          final reason =
                                              cancelReasons[selectedReasonIndex]
                                                  .tr;
                                          final cancelled =
                                              await (onConfirm ??
                                                  (r) => _cancelOrderById(
                                                    apiOrderId,
                                                    reason,
                                                  ))();
                                          if (!context.mounted) return;
                                          setModalState(
                                            () => cancelling = false,
                                          );
                                          if (!cancelled) return;
                                          Navigator.pop(context);
                                          onCancelled?.call();
                                          Get.to(
                                            () => OrderCancelledSuccessScreen(
                                              orderId: orderId,
                                              paid: paid,
                                            ),
                                          );
                                        },
                                        child: Container(
                                          height: 50,
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [
                                                Color(0xFFFF5216),
                                                Color(0xFFFFAE00),
                                              ],
                                              begin: Alignment.centerLeft,
                                              end: Alignment.centerRight,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              25,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            cancelling
                                                ? 'core_cancel_cancelling'.tr
                                                : 'core_cancel_order_title'.tr,
                                            style: AppFonts.outfit(
                                              color: Colors.white,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<bool> _cancelOrderById(int? orderId, String reason) async {
  if (orderId == null || orderId < 1 || !Get.isRegistered<OrderRepository>()) {
    showAppToast(
      'core_cancel_order_unavailable'.tr,
      backgroundColor: const Color(0xFFEF4444),
    );
    return false;
  }
  try {
    // No success toast: the cancelled screen that opens next says so, and
    // the toast covered its Back to Home button (C-B12, C-B13).
    await Get.find<OrderRepository>().cancelOrder(
      orderId: orderId,
      language: apiLanguageCode(),
      reason: reason,
    );
    return true;
  } on ApiException catch (error) {
    showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    return false;
  }
}
