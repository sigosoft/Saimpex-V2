import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../utils/app_fonts.dart';

/// Map pins for the Store Map: small red pins, a larger orange pin with a dark
/// name label above it for the selected store, and a red numbered bubble where
/// several stores sit close together. Each icon is drawn once, then cached.
class StoreMapIcons {
  static const double _scale = 3;
  static const Color _red = Color(0xFFE5483E);
  static const Color _orange = Color(0xFFF28B1C);
  static const Color _label = Color(0xFF2B2B2B);

  /// Where each icon touches the map: pins by their tip, the bubble by its
  /// centre.
  static const Offset pinAnchor = Offset(0.5, 1);
  static const Offset clusterAnchor = Offset(0.5, 0.5);

  final Map<String, BitmapDescriptor> _cache = {};

  BitmapDescriptor? redPinCached() => _cache['red'];
  BitmapDescriptor? selectedCached(String title) => _cache['selected|$title'];
  BitmapDescriptor? clusterCached(int count) => _cache['cluster|$count'];

  Future<BitmapDescriptor> redPin() async =>
      _cache['red'] ??= await _drawRedPin();

  Future<BitmapDescriptor> selectedPin(String title) async =>
      _cache['selected|$title'] ??= await _drawSelectedPin(title);

  Future<BitmapDescriptor> cluster(int count) async =>
      _cache['cluster|$count'] ??= await _drawCluster(count);

  /// A map pin: a circle with a point at the bottom.
  static Path _teardrop(double cx, double top, double width, double height) {
    final r = width / 2;
    final centre = Offset(cx, top + r);
    final head = Path()..addOval(Rect.fromCircle(center: centre, radius: r));
    final tail = Path()
      ..moveTo(cx - r * 0.78, centre.dy + r * 0.62)
      ..lineTo(cx, top + height)
      ..lineTo(cx + r * 0.78, centre.dy + r * 0.62)
      ..close();
    return Path.combine(PathOperation.union, head, tail);
  }

  static void _paintPin(
    Canvas canvas, {
    required double cx,
    required double top,
    required double width,
    required double height,
    required Color color,
  }) {
    final shape = _teardrop(cx, top, width, height);
    canvas.drawPath(
      shape.shift(Offset(0, 1.5 * _scale)),
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3 * _scale),
    );
    canvas.drawPath(shape, Paint()..color = color);
    canvas.drawCircle(
      Offset(cx, top + width / 2),
      width / 2 * 0.42,
      Paint()..color = Colors.white,
    );
  }

  static Future<BitmapDescriptor> _finish(
    ui.PictureRecorder recorder,
    double width,
    double height,
  ) async {
    final image = await recorder.endRecording().toImage(
      width.ceil(),
      height.ceil(),
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return BitmapDescriptor.bytes(
      bytes!.buffer.asUint8List(),
      width: width / _scale,
    );
  }

  static Future<BitmapDescriptor> _drawRedPin() async {
    const width = 26 * _scale;
    const height = 36 * _scale;
    final recorder = ui.PictureRecorder();
    _paintPin(
      Canvas(recorder),
      cx: width / 2,
      top: 2 * _scale,
      width: 22 * _scale,
      height: 31 * _scale,
      color: _red,
    );
    return _finish(recorder, width, height);
  }

  static Future<BitmapDescriptor> _drawSelectedPin(String title) async {
    final text = TextPainter(
      text: TextSpan(
        text: title,
        style: AppFonts.outfit(
          color: Colors.white,
          fontSize: 13 * _scale,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 190 * _scale);

    const pinWidth = 40 * _scale;
    const pillHeight = 28 * _scale;
    final pillWidth = text.width + 24 * _scale;
    final width = (pillWidth > pinWidth ? pillWidth : pinWidth) + 8 * _scale;
    const pinTop = 38 * _scale;
    const height = pinTop + 52 * _scale + 4 * _scale;
    final cx = width / 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Name label with a small pointer toward the pin.
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, 2 * _scale + pillHeight / 2),
        width: pillWidth,
        height: pillHeight,
      ),
      const Radius.circular(9 * _scale),
    );
    canvas.drawRRect(pill, Paint()..color = _label);
    canvas.drawPath(
      Path()
        ..moveTo(cx - 6 * _scale, pill.bottom - 1)
        ..lineTo(cx, pill.bottom + 6 * _scale)
        ..lineTo(cx + 6 * _scale, pill.bottom - 1)
        ..close(),
      Paint()..color = _label,
    );
    text.paint(
      canvas,
      Offset(cx - text.width / 2, pill.center.dy - text.height / 2),
    );

    _paintPin(
      canvas,
      cx: cx,
      top: pinTop,
      width: pinWidth,
      height: 52 * _scale,
      color: _orange,
    );
    return _finish(recorder, width, height);
  }

  static Future<BitmapDescriptor> _drawCluster(int count) async {
    const size = 48 * _scale;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const centre = Offset(size / 2, size / 2);
    canvas.drawCircle(
      centre.translate(0, 1.5 * _scale),
      20 * _scale,
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3 * _scale),
    );
    canvas.drawCircle(centre, 20 * _scale, Paint()..color = Colors.white);
    canvas.drawCircle(centre, 16.5 * _scale, Paint()..color = _red);
    final text = TextPainter(
      text: TextSpan(
        text: count > 99 ? '99+' : '$count',
        style: AppFonts.outfit(
          color: Colors.white,
          fontSize: 16 * _scale,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, centre - Offset(text.width / 2, text.height / 2));
    return _finish(recorder, size, size);
  }
}
