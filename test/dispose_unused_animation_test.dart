import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saimpex_v2/views/widgets/mic_button.dart';
import 'package:saimpex_v2/views/widgets/net_image.dart';

/// Closing a page whose mic was never used, or whose photo never showed its
/// loading shimmer, created the animation inside dispose(). That throws
/// ("Looking up a deactivated widget's ancestor is unsafe") and leaves the
/// page half removed, which later turned the whole screen red.
void main() {
  Future<void> openThenClose(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    expect(tester.takeException(), isNull);
  }

  testWidgets('mic button that was never used closes cleanly', (tester) async {
    await openThenClose(tester, MicButton(listening: false, onTap: () {}));
  });

  testWidgets('mic button closes cleanly while recording', (tester) async {
    await openThenClose(tester, MicButton(listening: true, onTap: () {}));
  });

  testWidgets('mic button still pulses when recording starts and stops', (
    tester,
  ) async {
    Widget mic(bool on) => MaterialApp(
      home: Scaffold(
        body: MicButton(listening: on, onTap: () {}),
      ),
    );
    await tester.pumpWidget(mic(false));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(mic(true));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(mic(false));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('photo that never showed its shimmer closes cleanly', (
    tester,
  ) async {
    await openThenClose(tester, const NetImage('', width: 40, height: 40));
  });
}
