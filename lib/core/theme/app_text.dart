import 'package:dashflow/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Every text style of the app, smallest to largest.
class AppText {
  AppText._();

  static const font = 'Inter';

  /// Digits of equal width, so times and amounts line up below each other.
  static const digits = [FontFeature.tabularFigures()];

  static const caption = TextStyle(
    fontFamily: font,
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.mutedForeground,
  );
  static const secondary = TextStyle(
    fontFamily: font,
    fontSize: 12.5,
    height: 1.4,
    color: AppColors.mutedForeground,
  );
  static const label = TextStyle(
    fontFamily: font,
    fontSize: 12.5,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: AppColors.secondary,
  );
  static const body = TextStyle(
    fontFamily: font,
    fontSize: 14,
    height: 1.45,
    color: AppColors.foreground,
  );
  static const strong = TextStyle(
    fontFamily: font,
    fontSize: 14,
    height: 1.35,
    fontWeight: FontWeight.w600,
    color: AppColors.foreground,
  );
  static const section = TextStyle(
    fontFamily: font,
    fontSize: 15.5,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: AppColors.foreground,
  );
  static const title = TextStyle(
    fontFamily: font,
    fontSize: 17.5,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.foreground,
  );
  static const number = TextStyle(
    fontFamily: font,
    fontSize: 19.5,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
    color: AppColors.foreground,
    fontFeatures: digits,
  );
  static const heading = TextStyle(
    fontFamily: font,
    fontSize: 24,
    height: 1.25,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    color: AppColors.foreground,
  );

  /// The name of the app while it starts.
  static const display = TextStyle(
    fontFamily: font,
    fontSize: 34,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.8,
    color: AppColors.foreground,
  );
}

extension AppTextColor on TextStyle {
  /// The same style in another colour of [AppColors].
  TextStyle tint(Color? color) => copyWith(color: color);
}
