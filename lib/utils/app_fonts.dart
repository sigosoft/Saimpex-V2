import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_locale.dart';

/// The app's text font: Outfit for Latin text, **Cairo** when the app is in
/// Arabic (Outfit has no Arabic letters; V2_DECISIONS §19). Same options as
/// `GoogleFonts.outfit`, so screens call `AppFonts.outfit(...)` instead.
class AppFonts {
  AppFonts._();

  static TextStyle outfit({
    TextStyle? textStyle,
    Color? color,
    Color? backgroundColor,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? wordSpacing,
    TextBaseline? textBaseline,
    double? height,
    Locale? locale,
    Paint? foreground,
    Paint? background,
    List<Shadow>? shadows,
    List<FontFeature>? fontFeatures,
    TextDecoration? decoration,
    Color? decorationColor,
    TextDecorationStyle? decorationStyle,
    double? decorationThickness,
  }) {
    final font = AppLocale.isRtl ? GoogleFonts.cairo : GoogleFonts.outfit;
    return font(
      textStyle: textStyle,
      color: color,
      backgroundColor: backgroundColor,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
      wordSpacing: wordSpacing,
      textBaseline: textBaseline,
      height: height,
      locale: locale,
      foreground: foreground,
      background: background,
      shadows: shadows,
      fontFeatures: fontFeatures,
      decoration: decoration,
      decorationColor: decorationColor,
      decorationStyle: decorationStyle,
      decorationThickness: decorationThickness,
    );
  }

  /// Screen headings drawn in a serif in Figma (login and OTP): DM Serif
  /// Display, regular weight. It has no Arabic letters, so Arabic uses Cairo
  /// bold like the rest of the app.
  static TextStyle heading({Color? color, double? fontSize, double? height}) {
    if (AppLocale.isRtl) {
      return GoogleFonts.cairo(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: height,
      );
    }
    return GoogleFonts.dmSerifDisplay(
      color: color,
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      height: height,
    );
  }
}
