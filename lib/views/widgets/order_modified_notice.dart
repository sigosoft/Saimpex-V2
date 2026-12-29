import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../utils/app_fonts.dart';
import '../../utils/mauritania_time.dart';
import '../../utils/store_labels.dart';

/// One admin edit of an order, from `modifications[]` (FIN-06).
class OrderModification {
  const OrderModification({required this.time, required this.remark});

  /// When Admin edited the order, in Mauritania time; null if the server sent no usable time.
  final DateTime? time;

  /// The admin's summary of the change ('' when there is none).
  final String remark;

  /// The edits in an order detail response, oldest first. Empty for an order nobody
  /// edited, and when the keys are missing (a server without FIN-06).
  static List<OrderModification> listFrom(Map<String, dynamic> detail) {
    final list = detail['modifications'];
    if (list is! List) return const [];
    return [
      for (final entry in list.whereType<Map>())
        OrderModification(
          time: _time('${entry['at_iso'] ?? ''}'),
          remark: _remark('${entry['remark'] ?? ''}'),
        ),
    ];
  }

  static DateTime? _time(String iso) {
    final parsed = DateTime.tryParse(iso);
    return parsed == null ? null : toMauritaniaTime(parsed);
  }

  /// The server's default summary is English text; show the translated one instead.
  static String _remark(String raw) {
    final text = raw.trim();
    if (text.isEmpty || text == 'null' || text == 'Order edited by admin') {
      return '';
    }
    return text;
  }

  String get timeText =>
      time == null ? '' : readableDateTime(time!.toIso8601String());
}

/// "Order updated" on an order's detail screen when Admin edited it (`is_modified` and
/// `modifications[]` from orderDetails, trackOrder and catalog/orderDetail), with the
/// history one tap away; nothing for an order nobody edited.
class OrderModifiedNotice extends StatefulWidget {
  const OrderModifiedNotice({super.key, required this.detail});

  final Map<String, dynamic> detail;

  @override
  State<OrderModifiedNotice> createState() => _OrderModifiedNoticeState();
}

class _OrderModifiedNoticeState extends State<OrderModifiedNotice> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final edits = OrderModification.listFrom(widget.detail);
    final flag = '${widget.detail['is_modified'] ?? ''}';
    if (edits.isEmpty && flag != '1' && flag != 'true') {
      return const SizedBox.shrink();
    }
    final latest = edits.isEmpty ? '' : edits.last.timeText;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFE08A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.edit_note_rounded,
                  color: Color(0xFFB7791F),
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'orders_modified_title'.tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFF2C2520),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (latest.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        'orders_modified_subtitle'.trParams({'time': latest}),
                        style: AppFonts.outfit(
                          color: const Color(0xFF6B5E54),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (edits.isNotEmpty) ...[
            InkWell(
              onTap: () => setState(() => _open = !_open),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      (_open ? 'orders_modified_hide' : 'orders_modified_view')
                          .tr,
                      style: AppFonts.outfit(
                        color: const Color(0xFFFF5216),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Icon(
                      _open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFFFF5216),
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
            if (_open)
              for (final edit in edits.reversed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (edit.timeText.isNotEmpty)
                        Text(
                          edit.timeText,
                          style: AppFonts.outfit(
                            color: const Color(0xFF6B5E54),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        edit.remark.isEmpty
                            ? 'orders_modified_default'.tr
                            : edit.remark,
                        style: AppFonts.outfit(
                          color: const Color(0xFF2C2520),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ],
      ),
    );
  }
}
