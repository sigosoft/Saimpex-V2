import 'package:flutter/material.dart';

/// The spinner a button shows in place of its label while its request runs
/// (the same one ADD uses).
class ButtonSpinner extends StatelessWidget {
  const ButtonSpinner({super.key, this.size = 20, this.color = Colors.white});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Takes no more room than the spinner, and is never stretched by a button
    // with a fixed size.
    return Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(strokeWidth: 2.2, color: color),
      ),
    );
  }
}
