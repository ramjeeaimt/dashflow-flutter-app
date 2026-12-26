import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/core/theme/app_dimens.dart';
import 'package:dashflow/core/theme/app_text.dart';
import 'package:dashflow/shared/ui/app_button.dart';
import 'package:flutter/material.dart';

export 'package:dashflow/core/theme/app_colors.dart';
export 'package:dashflow/core/theme/app_dimens.dart';
export 'package:dashflow/core/theme/app_text.dart';
export 'package:dashflow/shared/ui/app_button.dart';

/// The building blocks every screen is made of. They take every colour, size
/// and text style from `core/theme`, and screens only put them together.

/// A white block with a fine line around it. [flat] looks like an input, for
/// use inside a sheet or next to one. [tint] fills it to stand out.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool flat;

  /// Off for a card with a barely visible edge, as on the home page.
  final bool shadow;
  final Color? tint;

  const AppCard({
    super.key,
    required this.child,
    this.padding = AppSpace.card,
    this.onTap,
    this.flat = false,
    this.shadow = true,
    this.tint,
  });

  static final decoration = BoxDecoration(
    color: AppColors.card,
    borderRadius: AppRadius.l,
    border: Border.all(color: AppColors.border),
    boxShadow: AppShadow.card,
  );
  static final _soft = BoxDecoration(
    color: AppColors.card,
    borderRadius: AppRadius.l,
    border: Border.all(color: AppColors.borderSoft),
    boxShadow: AppShadow.soft,
  );
  static final _flat = BoxDecoration(
    color: AppColors.card,
    borderRadius: AppRadius.m,
    border: Border.all(color: AppColors.border),
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: tint != null
        ? BoxDecoration(color: tint, borderRadius: AppRadius.l)
        : flat
        ? _flat
        : shadow
        ? decoration
        : _soft,
    child: Material(
      type: MaterialType.transparency,
      borderRadius: flat ? AppRadius.m : AppRadius.l,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

/// A block in the brand colour, for the one thing on a page that matters most.
/// Text on it uses [AppColors.primaryForeground] and [AppColors.onBrandMuted].
class BrandCard extends StatelessWidget {
  final Widget child;

  /// Off for a card with a barely visible edge, as on the home page.
  final bool shadow;
  const BrandCard({super.key, required this.child, this.shadow = true});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: AppColors.brandGradient,
      borderRadius: AppRadius.xl,
      boxShadow: shadow ? AppShadow.raised : null,
    ),
    child: ClipRRect(
      borderRadius: AppRadius.xl,
      child: CustomPaint(
        painter: const _BrandPattern(),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: child,
        ),
      ),
    ),
  );
}

/// Two faint circles in the top corner of a [BrandCard].
class _BrandPattern extends CustomPainter {
  const _BrandPattern();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.onBrandPattern;
    final corner = Offset(size.width, 0);
    canvas
      ..drawCircle(corner, 170, paint)
      ..drawCircle(corner, 100, paint);
  }

  @override
  bool shouldRepaint(_BrandPattern old) => false;
}

/// The coloured area behind the top of a page. [rounded] ends it.
class BrandBackdrop extends StatelessWidget {
  final bool rounded;
  const BrandBackdrop({super.key, this.rounded = false});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: AppColors.headerGradient,
      borderRadius: rounded ? AppRadius.header : null,
    ),
    child: const SizedBox.expand(),
  );
}

/// Rows in one card with a line between them. For a handful of rows; long
/// lists use [AppSliverGroup].
class AppGroup extends StatelessWidget {
  final List<Widget> children;

  /// Off for a card with a barely visible edge, as on the home page.
  final bool shadow;
  const AppGroup({super.key, required this.children, this.shadow = true});

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    shadow: shadow,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const _RowDivider(),
          child,
        ],
      ],
    ),
  );
}

/// [AppGroup] for lists of any length: rows are built as they scroll in.
class AppSliverGroup extends StatelessWidget {
  final int count;
  final IndexedWidgetBuilder builder;
  const AppSliverGroup({super.key, required this.count, required this.builder});

  @override
  Widget build(BuildContext context) => DecoratedSliver(
    decoration: AppCard.decoration,
    sliver: SliverList.separated(
      itemCount: count,
      separatorBuilder: (_, _) => const _RowDivider(),
      itemBuilder: (context, i) =>
          Material(type: MaterialType.transparency, child: builder(context, i)),
    ),
  );
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) =>
      const Divider(indent: AppSpace.l, endIndent: AppSpace.l);
}

/// One line of a list: something on the left, a title with an optional second
/// line, something on the right.
class AppRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final TextStyle? titleStyle;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  const AppRow({
    super.key,
    this.leading,
    required this.title,
    this.titleStyle,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.chevron = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSize.row),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.l,
          vertical: AppSpace.m,
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, Gap.m],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle ?? AppText.strong,
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.secondary,
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[Gap.s, trailing!],
            if (chevron) ...[
              Gap.xs,
              const Icon(
                Icons.chevron_right_rounded,
                size: AppSize.icon,
                color: AppColors.mutedForeground,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// A label with its value on the right, for details.
class AppField extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const AppField(this.label, this.value, {super.key, this.bold = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: bold
              ? AppText.strong
              : AppText.body.tint(AppColors.mutedForeground),
        ),
        Gap.l,
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppText.strong.copyWith(
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: AppText.digits,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Something a person wrote, in a box below its label. For text that can be
/// longer than an [AppField] has room for.
class TextBox extends StatelessWidget {
  final String label;
  final String text;
  const TextBox(this.label, this.text, {super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FieldLabel(label),
      Container(
        padding: const EdgeInsets.all(AppSpace.m),
        decoration: BoxDecoration(
          color: AppColors.mutedSoft,
          borderRadius: AppRadius.m,
          border: Border.all(color: AppColors.border),
        ),
        child: Text(text, style: AppText.body),
      ),
    ],
  );
}

/// A small icon on a soft square, or a [round] one, of the same colour.
class IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final bool round;

  /// Thicker lines, for an icon that has no filled version.
  final bool bold;
  const IconTile(
    this.icon, {
    super.key,
    this.color = AppColors.primary,
    this.size = AppSize.tile,
    this.round = false,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.soft(color),
      borderRadius: round ? AppRadius.pill : AppRadius.m,
    ),
    child: Icon(
      icon,
      color: color,
      size: size * (bold ? 0.55 : 0.5),
      fontWeight: bold ? FontWeight.w900 : null,
    ),
  );
}

/// The initials of a person.
class Avatar extends StatelessWidget {
  final String name;
  final double size;
  final bool onBrand;
  const Avatar(
    this.name, {
    super.key,
    this.size = AppSize.tile,
    this.onBrand = false,
  });

  @override
  Widget build(BuildContext context) {
    final initials = name
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: onBrand ? AppColors.onBrandFaint : AppColors.primarySoft,
      child: Text(
        initials,
        textScaler: TextScaler.noScaling,
        style: AppText.strong.copyWith(
          color: onBrand ? AppColors.primaryForeground : AppColors.primary,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

/// A status in its colour.
class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final bool onBrand;

  /// White text on the full colour, for a status that should stand out.
  final bool solid;
  const Pill(this.text, this.color, {super.key, this.solid = false})
    : onBrand = false;

  /// For use on a [BrandCard].
  const Pill.onBrand(this.text, {super.key})
    : color = AppColors.primaryForeground,
      onBrand = true,
      solid = false;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpace.xs),
    decoration: BoxDecoration(
      color: onBrand
          ? AppColors.onBrandFaint
          : solid
          ? color
          : AppColors.soft(color),
      borderRadius: AppRadius.pill,
    ),
    child: Text(
      text,
      maxLines: 1,
      style: AppText.caption.copyWith(
        color: solid ? AppColors.primaryForeground : color,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

/// The title above a block, with an optional link on the right.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.s),
    child: SizedBox(
      height: AppSize.control,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.section,
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    ),
  );
}

/// Numbers side by side, each in its card. With [onTap] they also filter the
/// list below, and [selected] is the one that does so now.
class StatStrip extends StatelessWidget {
  final List<(String value, String label, Color color)> stats;
  final int? selected;
  final ValueChanged<int>? onTap;
  const StatStrip(this.stats, {super.key, this.selected, this.onTap});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, (value, label, color)) in stats.indexed) ...[
        if (i > 0) Gap.s,
        Expanded(
          child: Semantics(
            button: onTap != null,
            selected: onTap == null ? null : i == selected,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: AppRadius.l,
                border: i == selected
                    ? Border.all(color: color, width: 1.5)
                    : null,
              ),
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.xs,
                  vertical: AppSpace.m,
                ),
                onTap: onTap == null ? null : () => onTap!(i),
                child: Column(
                  children: [
                    Text(value, style: AppText.number.tint(color)),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.caption,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

/// How much of something is done, as a thick line.
class ProgressLine extends StatelessWidget {
  final double value;
  final bool onBrand;
  const ProgressLine(this.value, {super.key, this.onBrand = false});

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: AppSpace.s,
    borderRadius: AppRadius.pill,
    backgroundColor: onBrand ? AppColors.onBrandFaint : null,
    color: onBrand ? AppColors.primaryForeground : null,
  );
}

/// How much of something is done, as a ring around [child].
class ProgressRing extends StatelessWidget {
  final double value;
  final double size;
  final Color color;
  final Widget child;
  const ProgressRing({
    super.key,
    required this.value,
    required this.child,
    this.size = 108,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        CircularProgressIndicator(
          value: value,
          strokeWidth: 9,
          strokeAlign: CircularProgressIndicator.strokeAlignInside,
          strokeCap: StrokeCap.round,
          color: color,
          backgroundColor: AppColors.muted,
        ),
        Center(
          // Large system text must not push out of the ring.
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.l),
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        ),
      ],
    ),
  );
}

/// One day of a week strip: its name, its number and the colour of its status.
class DayCell extends StatelessWidget {
  final String name;
  final int day;
  final Color? status;
  final bool selected;
  final bool enabled;
  final String? semanticLabel;
  final VoidCallback? onTap;

  const DayCell({
    super.key,
    required this.name,
    required this.day,
    this.status,
    this.selected = false,
    this.enabled = true,
    this.semanticLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = status;
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      button: onTap != null,
      selected: selected,
      onTap: onTap,
      child: InkWell(
        borderRadius: AppRadius.m,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Column(
            children: [
              Text(name, maxLines: 1, style: AppText.caption),
              Gap.xs,
              Container(
                constraints: const BoxConstraints(maxWidth: 38),
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected || color == null
                      ? null
                      : AppColors.soft(color),
                  gradient: selected ? AppColors.buttonGradient : null,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$day',
                  textScaler: TextScaler.noScaling,
                  style: AppText.strong.tint(
                    selected
                        ? AppColors.primaryForeground
                        : !enabled
                        ? AppColors.faded(AppColors.mutedForeground)
                        : color ?? AppColors.foreground,
                  ),
                ),
              ),
              Gap.xs,
              StatusDot(selected ? color : null),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small dot in a status colour, or the room for one.
class StatusDot extends StatelessWidget {
  final Color? color;
  const StatusDot(this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

/// Pick one of a few options.
class Segmented<T> extends StatelessWidget {
  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onChanged;
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: AppSize.control - AppSpace.xs,
    padding: const EdgeInsets.all(AppSpace.xs),
    decoration: BoxDecoration(
      color: AppColors.muted,
      borderRadius: AppRadius.m,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: value, value: label) in options.entries)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == selected,
              child: Material(
                color: value == selected
                    ? AppColors.card
                    : AppColors.transparent,
                shadowColor: AppColors.shadowStrong,
                borderRadius: AppRadius.s,
                elevation: value == selected ? 2 : 0,
                child: InkWell(
                  borderRadius: AppRadius.s,
                  onTap: () => onChanged(value),
                  child: Center(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label.tint(
                        value == selected
                            ? AppColors.primary
                            : AppColors.mutedForeground,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// One of several choices, with a second line about it.
class ChoiceCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  const ChoiceCard({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? AppColors.primarySoft : AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.m,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.l,
            vertical: AppSpace.m,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppText.strong.tint(selected ? AppColors.primary : null),
              ),
              if (subtitle != null) Text(subtitle!, style: AppText.caption),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Blocks of equal width, two next to each other.
class TwoColumns extends StatelessWidget {
  final List<Widget> children;
  const TwoColumns({super.key, required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => Wrap(
      spacing: AppSpace.s,
      runSpacing: AppSpace.s,
      children: [
        for (final child in children)
          SizedBox(width: (box.maxWidth - AppSpace.s) / 2, child: child),
      ],
    ),
  );
}

/// A short message inside a form or a sheet, such as what went wrong.
class InlineNote extends StatelessWidget {
  final String text;
  final Color color;
  const InlineNote(this.text, {super.key, this.color = AppColors.error});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpace.m),
    decoration: BoxDecoration(
      color: AppColors.soft(color),
      borderRadius: AppRadius.m,
    ),
    child: Text(text, style: AppText.secondary.tint(color)),
  );
}

/// Shown while something loads.
class AppLoader extends StatelessWidget {
  final String? text;
  const AppLoader({super.key, this.text});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.xxl * 2),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (text != null) ...[Gap.l, Text(text!, style: AppText.secondary)],
      ],
    ),
  );
}

/// Shown in place of a list: nothing there, or it could not be loaded.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;
  final String actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.actionLabel = 'Retry',
    this.onAction,
  });

  const EmptyState.error(
    String message, {
    super.key,
    required VoidCallback onRetry,
  }) : icon = Icons.cloud_off_rounded,
       title = message,
       hint = null,
       actionLabel = 'Retry',
       onAction = onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.xxl,
      vertical: AppSpace.xxl * 2,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconTile(icon, size: 72),
        Gap.l,
        Text(title, textAlign: TextAlign.center, style: AppText.section),
        if (hint != null) ...[
          Gap.xs,
          Text(hint!, textAlign: TextAlign.center, style: AppText.secondary),
        ],
        if (onAction != null) ...[
          Gap.xl,
          AppButton(
            actionLabel,
            kind: AppButtonKind.soft,
            small: true,
            onPressed: onAction,
          ),
        ],
      ],
    ),
  );
}

/// A pull-to-refresh page body that is either loading, broken, empty or shows
/// its [slivers].
class AppListBody extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final bool loading;
  final String? error;
  final EmptyState? empty;
  final List<Widget> slivers;

  const AppListBody({
    super.key,
    required this.onRefresh,
    required this.loading,
    required this.error,
    required this.empty,
    required this.slivers,
  });

  @override
  Widget build(BuildContext context) {
    final Widget? instead = loading
        ? const Center(child: AppLoader())
        : error != null
        ? EmptyState.error(error!, onRetry: onRefresh)
        : empty;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: AppSpace.tabPage(context),
            sliver: SliverMainAxisGroup(
              slivers: instead == null
                  ? slivers
                  : [SliverToBoxAdapter(child: instead)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Keeps the main button of a page in reach at the bottom.
class BottomAction extends StatelessWidget {
  final Widget child;
  const BottomAction({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.card,
      border: Border(top: BorderSide(color: AppColors.border)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        // Not inside the scaffold body, so it has to clear the keyboard itself.
        padding: EdgeInsets.fromLTRB(
          AppSpace.l,
          AppSpace.m,
          AppSpace.l,
          AppSpace.m + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: child,
      ),
    ),
  );
}

/// The label above an input.
class FieldLabel extends StatelessWidget {
  final String text;
  const FieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s),
    child: Text(text, style: AppText.label),
  );
}

/// Steps through days or months: back, the current one, forward.
class PeriodPicker extends StatelessWidget {
  final String label;
  final String unit;
  final VoidCallback onPrevious;

  /// Null on the last period there is.
  final VoidCallback? onNext;
  final VoidCallback onPick;
  const PeriodPicker({
    super.key,
    required this.label,
    required this.unit,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => AppCard(
    flat: true,
    padding: EdgeInsets.zero,
    child: SizedBox(
      height: AppSize.control,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous $unit',
            onPressed: onPrevious,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: InkWell(
              onTap: onPick,
              child: Center(
                child: Text(label, maxLines: 1, style: AppText.strong),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next $unit',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    ),
  );
}

/// The filter button next to a search input. The first option shows all.
class FilterMenu<T> extends StatelessWidget {
  final Map<T, String> options;
  final T selected;
  final String tooltip;
  final ValueChanged<T> onChanged;
  const FilterMenu({
    super.key,
    required this.options,
    required this.selected,
    required this.tooltip,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final values = options.keys.toList();
    // By position: a menu ignores a tap on an option whose value is null.
    return PopupMenuButton<int>(
      tooltip: tooltip,
      initialValue: values.indexOf(selected),
      onSelected: (i) => onChanged(values[i]),
      itemBuilder: (_) => [
        for (final (i, value) in values.indexed)
          PopupMenuItem(
            value: i,
            child: Text(options[value]!, style: AppText.body),
          ),
      ],
      child: AppIconBox(Icons.tune_rounded, active: selected != values.first),
    );
  }
}

/// The search input above a list.
class SearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const SearchField({super.key, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) => TextField(
    onChanged: onChanged,
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search_rounded, size: AppSize.icon),
    ),
  );
}

/// The eye at the end of a password input.
class ShowPasswordButton extends StatelessWidget {
  final bool hidden;
  final VoidCallback onPressed;
  const ShowPasswordButton({
    super.key,
    required this.hidden,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: hidden ? 'Show password' : 'Hide password',
    onPressed: onPressed,
    icon: Icon(
      hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
      size: AppSize.icon,
    ),
  );
}

/// Something that opens a picker but looks like an input.
class PickerField extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool placeholder;
  final VoidCallback onTap;
  final Widget? trailing;
  const PickerField({
    super.key,
    required this.icon,
    required this.text,
    required this.onTap,
    this.placeholder = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) => AppCard(
    flat: true,
    padding: EdgeInsets.zero,
    onTap: onTap,
    child: SizedBox(
      height: AppSize.control,
      child: Row(
        children: [
          Gap.l,
          Icon(icon, size: AppSize.iconSmall, color: AppColors.mutedForeground),
          Gap.m,
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.tint(
                placeholder ? AppColors.mutedForeground : null,
              ),
            ),
          ),
          trailing ?? Gap.m,
        ],
      ),
    ),
  );
}

/// The inside of a bottom sheet: title, content, and room for the keyboard.
class AppSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? badge;
  final List<Widget> children;
  const AppSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.xl,
        AppSpace.m,
        AppSpace.xl,
        AppSpace.xl + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: AppRadius.pill,
              ),
            ),
          ),
          Gap.l,
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.title),
                    if (subtitle != null)
                      Text(subtitle!, style: AppText.secondary),
                  ],
                ),
              ),
              ?badge,
            ],
          ),
          Gap.l,
          ...children,
        ],
      ),
    ),
  );
}

Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );

/// Asks before something that cannot be undone. True only on a clear yes.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String cancel = 'Cancel',
  bool danger = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        AppButton(
          cancel,
          small: true,
          kind: AppButtonKind.outline,
          onPressed: () => Navigator.pop(ctx, false),
        ),
        AppButton(
          action,
          small: true,
          kind: danger ? AppButtonKind.danger : AppButtonKind.primary,
          onPressed: () => Navigator.pop(ctx, true),
        ),
      ],
    ),
  );
  return answer ?? false;
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: error ? AppColors.error : null,
      ),
    );
}

/// Which page of a few is open.
class PageDots extends StatelessWidget {
  final int count;
  final int current;
  const PageDots({super.key, required this.count, required this.current});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          height: AppSpace.s,
          width: i == current ? AppSpace.xxl : AppSpace.s,
          decoration: BoxDecoration(
            color: i == current ? AppColors.primary : AppColors.border,
            borderRadius: AppRadius.pill,
          ),
        ),
    ],
  );
}
