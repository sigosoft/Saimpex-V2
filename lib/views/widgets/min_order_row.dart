import 'package:flutter/material.dart';

import '../../utils/app_fonts.dart';
import '../../utils/store_labels.dart';

/// "Minimum order: 100 MRU" under a store's time and distance, as on the
/// restaurant page (no Figma element). Nothing when the store has none.
class MinOrderRow extends StatelessWidget {
  const MinOrderRow(this.value, {super.key});

  /// The server's `min_order_value`.
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final label = minOrderLabel(value);
    if (label.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Icon(
            Icons.shopping_bag_outlined,
            color: Color(0xFFFF5216),
            size: 13,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: AppFonts.outfit(
                color: const Color(0xFF7A6A60),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
