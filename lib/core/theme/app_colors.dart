import 'package:flutter/material.dart';

/// The Dashflow web palette, ported 1:1 so the app reads as the same product.
///
/// Warm paper background, warm ink text, a single green primary, and hairline
/// warm borders. Use these everywhere instead of ad-hoc `Color(0xFF...)` values.
class AppColors {
  AppColors._();

  // Surfaces
  static const Color background = Color(0xFFF7F6F2); // warm paper
  static const Color card = Color(0xFFFFFFFF);
  static const Color muted = Color(0xFFEFEDE7);
  static const Color input = Color(0xFFFFFFFF);

  // Text
  static const Color foreground = Color(0xFF1D1C19); // warm ink
  static const Color mutedForeground = Color(0xFF716E64);

  // Lines
  static const Color border = Color(0xFFE7E4DD); // warm hairline

  // Brand
  static const Color primary = Color(0xFF17694E); // green
  static const Color primaryForeground = Color(0xFFFFFFFF);
  static const Color secondary = Color(0xFF514F48);

  // Status
  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFA16207);
  static const Color error = Color(0xFFB3261E);

  // Dark chrome (matches the web sidebar)
  static const Color sidebar = Color(0xFF191A17);
  static const Color sidebarForeground = Color(0xFFF4F3EE);

  // Convenience tints
  static Color primarySoft = primary.withValues(alpha: 0.10);
  static Color successSoft = success.withValues(alpha: 0.10);
  static Color warningSoft = warning.withValues(alpha: 0.12);
  static Color errorSoft = error.withValues(alpha: 0.10);

  /// Phase/status → colour, matching the web board.
  static Color statusColor(String? status) {
    switch ((status ?? '').toLowerCase()) {
      case 'completed':
      case 'complete':
      case 'done':
        return success;
      case 'in-progress':
      case 'in progress':
      case 'development':
        return primary;
      case 'review':
      case 'testing':
        return warning;
      default:
        return mutedForeground;
    }
  }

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
