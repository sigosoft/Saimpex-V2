import 'package:flutter/material.dart';

/// Lifts a bottom sheet above the on-screen keyboard.
///
/// A modal bottom sheet does not move for the keyboard by itself, so a text
/// field in it ended up hidden behind the keys (Asana: pharmacy product sheet,
/// 22 Dec). The sheet gets the keyboard's height as bottom padding, so it
/// shrinks and its own scroll view keeps the focused field in view.
class KeyboardAwareSheet extends StatelessWidget {
  final Widget child;

  const KeyboardAwareSheet({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: child,
      ),
    );
  }
}

/// [showModalBottomSheet] whose sheet moves up with the keyboard.
Future<T?> showKeyboardAwareSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  Color? barrierColor,
  bool isScrollControlled = true,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  ShapeBorder? shape,
  Clip? clipBehavior,
  BoxConstraints? constraints,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: backgroundColor,
    barrierColor: barrierColor,
    shape: shape,
    clipBehavior: clipBehavior,
    constraints: constraints,
    builder: (sheetContext) =>
        KeyboardAwareSheet(child: Builder(builder: builder)),
  );
}
