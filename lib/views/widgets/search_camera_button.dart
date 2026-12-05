import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../all_search_screen.dart';
import '../home_scanner_screen.dart';

/// Holds a search controller for screens that are not stateful.
class ScanSearchHost extends StatefulWidget {
  const ScanSearchHost({super.key, required this.builder});

  final Widget Function(TextEditingController controller) builder;

  @override
  State<ScanSearchHost> createState() => _ScanSearchHostState();
}

class _ScanSearchHostState extends State<ScanSearchHost> {
  final TextEditingController controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(controller);
}

class SearchCameraButton extends StatefulWidget {
  const SearchCameraButton({
    super.key,
    required this.controller,
    required this.child,
    this.onFilled,
  });

  final TextEditingController controller;
  final Widget child;
  final ValueChanged<String>? onFilled;

  @override
  State<SearchCameraButton> createState() => _SearchCameraButtonState();
}

class _SearchCameraButtonState extends State<SearchCameraButton> {
  bool _busy = false;

  /// The photo goes to the server's image search (Claude), the same as the
  /// home search box: it names the main product and lists only matching
  /// products. The on-device labeller used before said "Food" for a tomato
  /// photo and typed that into the box.
  Future<void> _scan() async {
    if (_busy) return;
    _busy = true;
    try {
      final path = await Get.to<String>(() => const HomeScannerScreen());
      if (path == null || !mounted) return;
      await Get.to(() => AllSearchScreen(imagePath: path));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _busy ? null : _scan,
      behavior: HitTestBehavior.opaque,
      child: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFFF5216),
              ),
            )
          : ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Colors.black,
                BlendMode.srcIn,
              ),
              child: widget.child,
            ),
    );
  }
}
