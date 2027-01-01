import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/network/api_exception.dart';
import '../../models/order_repository.dart';
import '../../utils/api_language.dart';
import '../../utils/app_fonts.dart';
import '../order_updated_detail_screen.dart';

/// The store proposed changes to this order (a substitute, a smaller
/// quantity) and waits for an answer: shown on the order and tracking pages,
/// which only My Orders did, so a request was missed until its time ran out.
/// Hidden when nothing is waiting.
class PendingChangesNotice extends StatefulWidget {
  const PendingChangesNotice({
    super.key,
    required this.orderId,
    this.orderCode = '',
    this.storeName = '',
  });

  final int orderId;
  final String orderCode;
  final String storeName;

  /// How often an open page looks for a new request.
  static const refreshEvery = Duration(seconds: 30);

  @override
  State<PendingChangesNotice> createState() => _PendingChangesNoticeState();
}

class _PendingChangesNoticeState extends State<PendingChangesNotice>
    with WidgetsBindingObserver {
  Timer? _timer;
  int _pending = 0;
  num _due = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      _startTimer();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(PendingChangesNotice.refreshEvery, (_) => _load());
  }

  Future<void> _load() async {
    if (!Get.isRegistered<OrderRepository>()) return;
    try {
      final data = await Get.find<OrderRepository>().substitutions(
        orderId: widget.orderId,
        language: apiLanguageCode(),
      );
      if (!mounted) return;
      final rows = data['substitutions'];
      setState(() {
        _pending = rows is List
            ? rows
                  .whereType<Map>()
                  .where((row) => row['status'] == 'pending')
                  .length
            : 0;
        _due = num.tryParse('${data['amount_due'] ?? ''}') ?? 0;
      });
    } on ApiException {
      // Keeps what it showed; tried again shortly.
    }
  }

  Future<void> _review() async {
    await Get.to(
      () => OrderUpdatedDetailScreen(
        orderId: widget.orderId,
        orderCode: widget.orderCode,
        storeName: widget.storeName,
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_pending == 0 && _due <= 0) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFC9B3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.swap_horiz_rounded,
                color: Color(0xFFFF5216),
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _pending > 0 ? 'subs_notice'.tr : 'subs_notice_due'.tr,
                  style: AppFonts.outfit(
                    color: const Color(0xFF2C2520),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5216),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            onPressed: _review,
            child: Text(
              'subs_review'.tr,
              style: AppFonts.outfit(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
