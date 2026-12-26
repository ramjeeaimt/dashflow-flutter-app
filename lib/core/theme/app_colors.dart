import 'package:flutter/material.dart';

/// The whole palette. The brand blue comes from the logo; everything else is a
/// cool neutral or a status colour. Screens take colours from here and never
/// write their own, so changing a value here changes the whole app.
class AppColors {
  AppColors._();

  // Surfaces
  static const Color background = Color(0xFFFFFFFF);
  static const Color card = Color(0xFFFFFFFF);
  static const Color muted = Color(0xFFE9EEF4);
  static const Color mutedSoft = Color(0xFFF6F8FB);
  static const Color input = Color(0xFFFFFFFF);
  static const Color transparent = Color(0x00000000);

  // Text
  static const Color foreground = Color(0xFF0F1B2A);
  static const Color mutedForeground = Color(0xFF5A6779);

  // Lines and shadows
  static const Color border = Color(0xFFE1E7EE);
  static const Color borderSoft = Color(0xFFF3F6F9);
  static const Color shadow = Color(0x0D102A3E);
  static const Color shadowSoft = Color(0x0F102A3E);
  static const Color shadowStrong = Color(0x33102A3E);
  static const Color scrim = Color(0x8A0F1B2A);

  // Brand
  static const Color primary = Color(0xFF2A5F86);
  static const Color primaryDark = Color(0xFF11304A);
  static const Color primaryLight = Color(0xFF35739F);
  static const Color primaryForeground = Color(0xFFFFFFFF);
  static const Color secondary = Color(0xFF3D4B5C);

  /// On top of the brand colour: second-line text, tracks and quiet surfaces.
  static const Color onBrandMuted = Color(0xD1FFFFFF);
  static const Color onBrandFaint = Color(0x29FFFFFF);
  static const Color onBrandPattern = Color(0x0FFFFFFF);

  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDark, primary, primaryLight],
    stops: [0, 0.7, 1],
  );

  /// Light in the middle, behind the logo, and dark towards the edges.
  static const RadialGradient splashGradient = RadialGradient(
    center: Alignment(0, -0.1),
    radius: 1.15,
    colors: [primaryLight, primary, primaryDark],
    stops: [0, 0.35, 1],
  );

  /// Only from left to right, so the app bar and what is below it join up.
  static const LinearGradient headerGradient = LinearGradient(
    colors: [primaryDark, primary, primaryLight],
    stops: [0, 0.7, 1],
  );
  static const LinearGradient buttonGradient = LinearGradient(
    colors: [primary, primaryLight],
  );

  // Status
  static const Color success = Color(0xFF14804A);
  static const Color warning = Color(0xFFA85B00);
  static const Color error = Color(0xFFC42B2B);
  static const Color info = Color(0xFF0B7583);
  static const Color accent = Color(0xFF6A4BB0);

  // Dark surfaces, such as the message bar
  static const Color sidebar = Color(0xFF14212F);
  static const Color sidebarForeground = Color(0xFFF3F6FA);

  /// The light background that belongs to a status or brand colour.
  static Color soft(Color color) =>
      color == primary ? primarySoft : color.withValues(alpha: 0.11);
  static const Color primarySoft = Color(0xFFE8F2FA);

  /// A step darker than [primarySoft].
  static const Color primaryTint = Color(0xFFCDE2F2);
  static final Color successSoft = soft(success);
  static final Color warningSoft = soft(warning);
  static final Color errorSoft = soft(error);

  /// Something that cannot be used right now.
  static Color faded(Color color) => color.withValues(alpha: 0.45);

  /// Priority → colour.
  static Color priorityColor(String? priority) {
    switch ((priority ?? '').toLowerCase()) {
      case 'urgent':
      case 'high':
        return error;
      case 'medium':
        return warning;
      default:
        return mutedForeground;
    }
  }
}
