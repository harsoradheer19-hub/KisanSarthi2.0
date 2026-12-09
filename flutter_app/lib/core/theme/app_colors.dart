import 'package:flutter/material.dart';

/// Fixed Kisan Sarthi colour palette.
/// Strictly adheres to the design specification without purple, neon, or glossy effects.
class AppColors {
  AppColors._();

  static const Color primaryGreen = Color(0xFF198754);
  static const Color darkGreen = Color(0xFF14532D);
  static const Color lightGreen = Color(0xFFEAF5EC);
  static const Color background = Color(0xFFFFFFFF);
  static const Color secondaryBackground = Color(0xFFF8FBF8);
  static const Color primaryText = Color(0xFF172B24);
  static const Color secondaryText = Color(0xFF64748B);

  static const Color border = Color(0xFFDDE7DF);
  static const Color divider = Color(0xFFE5EDE7);

  // Subtle cream/yellow/orange reserved strictly for warning or weather/feature card accents
  static const Color subtleCream = Color(0xFFFDF6E2);
  static const Color precautionBackground = Color(0xFFFEF5E1);
  static const Color warningOrange = Color(0xFFD97706);
  static const Color sunYellow = Color(0xFFF59E0B);

  static const Color errorRed = Color(0xFFB91C1C);
  static const Color errorBackground = Color(0xFFFEF2F2);
}
