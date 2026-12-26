import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/core/theme/app_dimens.dart';
import 'package:dashflow/core/theme/app_text.dart';
import 'package:flutter/material.dart';

/// How each kind of button looks. Used by the theme and by `AppButton`.
class AppButtonStyles {
  AppButtonStyles._();

  static ButtonStyle _base({
    required Color background,
    required Color foreground,
    Color? border,
    Gradient? gradient,
  }) => ElevatedButton.styleFrom(
    backgroundColor: background,
    foregroundColor: foreground,
    disabledBackgroundColor: gradient == null
        ? background
        : AppColors.faded(background),
    disabledForegroundColor: gradient == null
        ? AppColors.faded(foreground)
        : foreground,
    elevation: 0,
    shadowColor: AppColors.transparent,
    surfaceTintColor: AppColors.transparent,
    minimumSize: const Size(AppSize.control, AppSize.control),
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
    textStyle: AppText.strong,
    side: border == null ? null : BorderSide(color: border),
    shape: RoundedRectangleBorder(borderRadius: AppRadius.m),
    // Never null: a style without its own would get the theme's gradient.
    backgroundBuilder: (_, states, child) =>
        gradient == null || states.contains(WidgetState.disabled)
        ? child!
        : DecoratedBox(
            decoration: BoxDecoration(gradient: gradient),
            child: child,
          ),
  );

  static final primary = _base(
    background: AppColors.primary,
    foreground: AppColors.primaryForeground,
    gradient: AppColors.buttonGradient,
  );
  static final soft = _base(
    background: AppColors.primarySoft,
    foreground: AppColors.primary,
  );
  static final outline = _base(
    background: AppColors.card,
    foreground: AppColors.foreground,
    border: AppColors.border,
  );
  static final onBrand = _base(
    background: AppColors.onBrandFaint,
    foreground: AppColors.primaryForeground,
  );
  static final danger = _base(
    background: AppColors.error,
    foreground: AppColors.primaryForeground,
  );
  static final dangerSoft = _base(
    background: AppColors.errorSoft,
    foreground: AppColors.error,
  );

  /// Laid over another style for app bars and dialogs.
  static final small = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(
      Size(AppSize.controlSmall, AppSize.controlSmall),
    ),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: AppSpace.m),
    ),
    textStyle: const WidgetStatePropertyAll(AppText.label),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: AppRadius.pill),
    ),
    tapTargetSize: MaterialTapTargetSize.padded,
  );
}
