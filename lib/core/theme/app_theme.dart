import 'package:dashflow/core/theme/app_buttons.dart';
import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/core/theme/app_dimens.dart';
import 'package:dashflow/core/theme/app_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Turns [AppColors], [AppText] and the sizes into the app-wide [ThemeData], so
/// plain Material widgets already look right and screens need no styling.
class AppTheme {
  AppTheme._();

  static final _control = RoundedRectangleBorder(borderRadius: AppRadius.m);

  static OutlineInputBorder _inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: AppRadius.m,
        borderSide: BorderSide(color: color, width: width),
      );

  static WidgetStateProperty<T> _whenSelected<T>(T selected, T otherwise) =>
      WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? selected : otherwise,
      );

  static ThemeData get light {
    // Material spreads small letters apart; Inter is drawn to need no spacing.
    final typography = Typography.material2021();
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: AppText.font,
      typography: typography.copyWith(
        englishLike: typography.englishLike.apply(letterSpacingFactor: 0),
        dense: typography.dense.apply(letterSpacingFactor: 0),
        tall: typography.tall.apply(letterSpacingFactor: 0),
      ),
      colorScheme: const ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.primaryForeground,
        secondary: AppColors.secondary,
        onSecondary: AppColors.primaryForeground,
        surface: AppColors.card,
        onSurface: AppColors.foreground,
        onSurfaceVariant: AppColors.mutedForeground,
        error: AppColors.error,
        onError: AppColors.primaryForeground,
        outline: AppColors.border,
        scrim: AppColors.scrim,
      ),
    );

    return base.copyWith(
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.background,
      // Inputs and drop-downs take their text style from here.
      textTheme: base.textTheme.copyWith(
        headlineMedium: AppText.heading,
        titleLarge: AppText.title,
        titleMedium: AppText.body,
        bodyLarge: AppText.body,
        bodyMedium: AppText.body,
        bodySmall: AppText.secondary,
        labelLarge: AppText.strong,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: AppSize.toolbar,
        titleSpacing: AppSpace.l,
        centerTitle: false,
        surfaceTintColor: AppColors.transparent,
        iconTheme: const IconThemeData(
          color: AppColors.foreground,
          size: AppSize.icon,
        ),
        titleTextStyle: AppText.title,
        actionsPadding: const EdgeInsets.only(right: AppSpace.l),
        // The phone's own bar below the app continues the page.
        systemOverlayStyle: SystemUiOverlayStyle.dark.copyWith(
          systemNavigationBarColor: AppColors.background,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.card,
        surfaceTintColor: AppColors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.l),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppButtonStyles.primary,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppButtonStyles.outline,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(AppSize.controlSmall, AppSize.controlSmall),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
          textStyle: AppText.label,
          shape: _control,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        strokeWidth: 3,
        linearTrackColor: AppColors.muted,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: _whenSelected(AppColors.success, AppColors.transparent),
        checkColor: WidgetStateProperty.all(AppColors.primaryForeground),
        side: const BorderSide(color: AppColors.mutedForeground, width: 1.5),
        shape: const CircleBorder(),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: AppColors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xl),
        titleTextStyle: AppText.title,
        contentTextStyle: AppText.body.tint(AppColors.mutedForeground),
        actionsPadding: const EdgeInsets.fromLTRB(
          AppSpace.l,
          0,
          AppSpace.l,
          AppSpace.l,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.card,
        surfaceTintColor: AppColors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.l),
        textStyle: AppText.body,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.sidebar,
        contentTextStyle: AppText.body.tint(AppColors.sidebarForeground),
        shape: _control,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.card,
        surfaceTintColor: AppColors.transparent,
        modalBarrierColor: AppColors.scrim,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.input,
        isDense: true,
        hintStyle: AppText.body.tint(AppColors.mutedForeground),
        labelStyle: AppText.body.tint(AppColors.mutedForeground),
        errorStyle: AppText.caption.tint(AppColors.error),
        counterStyle: AppText.caption,
        prefixIconColor: AppColors.mutedForeground,
        suffixIconColor: AppColors.mutedForeground,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.l,
          vertical: 15,
        ),
        border: _inputBorder(AppColors.border),
        enabledBorder: _inputBorder(AppColors.border),
        focusedBorder: _inputBorder(AppColors.primary, 1.5),
        errorBorder: _inputBorder(AppColors.error),
        focusedErrorBorder: _inputBorder(AppColors.error, 1.5),
      ),
    );
  }
}
