import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/network/api_exception.dart';
import '../models/order_repository.dart';
import '../utils/api_language.dart';
import '../utils/app_fonts.dart';
import '../utils/toast_helper.dart';

/// "Invoice" on a delivered order: asks the server for the signed printable
/// invoice link (the one WhatsApp sends) and opens it in the browser, where it
/// can be printed or saved as PDF.
class OrderInvoiceButton extends StatefulWidget {
  const OrderInvoiceButton({super.key, required this.orderId});

  /// The numeric order id.
  final int orderId;

  @override
  State<OrderInvoiceButton> createState() => _OrderInvoiceButtonState();
}

class _OrderInvoiceButtonState extends State<OrderInvoiceButton> {
  bool _loading = false;

  Future<void> _open() async {
    if (_loading || !Get.isRegistered<OrderRepository>()) return;
    setState(() => _loading = true);
    try {
      final url = await Get.find<OrderRepository>().invoiceUrl(
        orderId: widget.orderId,
        language: apiLanguageCode(),
      );
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        showAppToast(
          'orders_invoice_unavailable'.tr,
          backgroundColor: const Color(0xFFEF4444),
        );
      }
    } on ApiException catch (error) {
      showAppToast(error.message, backgroundColor: const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _open,
      child: Container(
        width: double.infinity,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFFF6ECE5),
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.center,
        child: _loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFFFF5216),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.receipt_long_rounded,
                    color: Color(0xFFFF5216),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'orders_invoice'.tr,
                    style: AppFonts.outfit(
                      color: const Color(0xFF2C2520),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
