import 'package:dashflow/core/theme/app_buttons.dart';
import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/core/theme/app_dimens.dart';
import 'package:flutter/material.dart';

/// [onBrand] is for use on the brand colour.
enum AppButtonKind { primary, soft, outline, onBrand, danger, dangerSoft }

/// The button of the app. Fills the width unless [small], and shows a spinner
/// instead of its label while [busy].
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonKind kind;
  final bool busy;
  final bool small;

  const AppButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.kind = AppButtonKind.primary,
    this.busy = false,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    final look = switch (kind) {
      AppButtonKind.primary => AppButtonStyles.primary,
      AppButtonKind.soft => AppButtonStyles.soft,
      AppButtonKind.outline => AppButtonStyles.outline,
      AppButtonKind.onBrand => AppButtonStyles.onBrand,
      AppButtonKind.danger => AppButtonStyles.danger,
      AppButtonKind.dangerSoft => AppButtonStyles.dangerSoft,
    };
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    final button = ElevatedButton(
      style: small ? AppButtonStyles.small.merge(look) : look,
      onPressed: busy ? null : onPressed,
      child: busy
          ? SizedBox.square(
              dimension: AppSize.iconSmall,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: look.foregroundColor?.resolve({}),
              ),
            )
          : icon == null
          ? text
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: small ? AppSize.iconSmall : AppSize.icon),
                Gap.s,
                Flexible(child: text),
              ],
            ),
    );
    return small ? button : SizedBox(width: double.infinity, child: button);
  }
}

/// A square button with only an icon. [onBrand] is for the coloured header;
/// [active] marks a filter that is in use.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool onBrand;
  final bool active;

  const AppIconButton(
    this.icon, {
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.onBrand = false,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      label: tooltip,
      excludeSemantics: true,
      onTap: onPressed,
      child: AppIconBox(
        icon,
        onTap: onPressed,
        onBrand: onBrand,
        active: active,
      ),
    ),
  );
}

/// The look of [AppIconButton], for places that handle the tap themselves,
/// such as a menu.
class AppIconBox extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool onBrand;
  final bool active;

  const AppIconBox(
    this.icon, {
    super.key,
    this.onTap,
    this.onBrand = false,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: active
        ? AppColors.primary
        : onBrand
        ? AppColors.onBrandFaint
        : AppColors.card,
    shape: RoundedRectangleBorder(
      borderRadius: AppRadius.m,
      side: active || onBrand
          ? BorderSide.none
          : const BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox.square(
        dimension: onBrand ? AppSize.tile : AppSize.control,
        child: Icon(
          icon,
          size: AppSize.icon,
          color: active || onBrand
              ? AppColors.primaryForeground
              : AppColors.foreground,
        ),
      ),
    ),
  );
}
