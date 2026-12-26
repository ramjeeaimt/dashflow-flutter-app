import 'dart:math' as math;

import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/core/theme/app_dimens.dart';
import 'package:dashflow/core/theme/app_text.dart';
import 'package:dashflow/shared/ui/tab_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One tab of [AppBottomBar].
typedef AppTab = ({TabIcon icon, String label});

/// The tabs of the app as round buttons in a soft, rounded bar. The open one
/// widens into a filled pill with its name next to the icon.
class AppBottomBar extends StatelessWidget {
  final List<AppTab> tabs;
  final int current;
  final ValueChanged<int> onChanged;
  const AppBottomBar({
    super.key,
    required this.tabs,
    required this.current,
    required this.onChanged,
  });

  /// Both the pill that grows and the one that shrinks use these, so the bar
  /// keeps its width meanwhile.
  static const _duration = Duration(milliseconds: 320);
  static const _curve = Curves.easeInOutCubic;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.m,
        AppSpace.s,
        AppSpace.m,
        AppSpace.m,
      ),
      child: LayoutBuilder(builder: (_, space) => _buildBar(space.maxWidth)),
    ),
  );

  Widget _buildBar(double width) {
    final others = tabs.length - 1;
    // What the buttons can have between them. The one is for rounding.
    final room = width - 2 * AppSpace.s - others * AppSpace.xs - 1;
    // Narrow phones get smaller circles, so that the name stays readable.
    final circle = ((room - AppSize.tabPill) / others).clamp(
      AppSize.tabCircleSmall,
      AppSize.tabCircle,
    );
    final pill = math.min(AppSize.tabPill, room - others * circle);

    return Center(
      heightFactor: 1,
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: AppRadius.pill,
          boxShadow: AppShadow.card,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpace.xs,
          children: [
            for (final (i, tab) in tabs.indexed)
              _buildTab(i, tab, circle, pill),
          ],
        ),
      ),
    );
  }

  Widget _buildTab(int index, AppTab tab, double circle, double pill) {
    final open = index == current;
    void select() {
      if (!open) HapticFeedback.selectionClick();
      onChanged(index);
    }

    return Semantics(
      button: true,
      selected: open,
      label: tab.label,
      excludeSemantics: true,
      onTap: select,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: select,
        child: AnimatedContainer(
          duration: _duration,
          curve: _curve,
          width: open ? pill : circle,
          height: circle,
          padding: EdgeInsets.symmetric(
            horizontal: (circle - AppSize.tabIcon) / 2,
          ),
          decoration: BoxDecoration(
            color: open ? AppColors.primary : AppColors.primaryTint,
            borderRadius: AppRadius.pill,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TabIconView(
                tab.icon,
                open: open,
                color: AppColors.primary,
                openColor: AppColors.primaryForeground,
              ),
              // A closed tab has no room left, which hides the name.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpace.s),
                    child: _TabName(tab.label, open: open),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The name of a tab. It is written from left to right while the icon next to
/// it draws itself.
class _TabName extends StatefulWidget {
  final String name;
  final bool open;
  const _TabName(this.name, {required this.open});

  @override
  State<_TabName> createState() => _TabNameState();
}

class _TabNameState extends State<_TabName>
    with SingleTickerProviderStateMixin {
  late final _writing = AnimationController(
    vsync: this,
    duration: TabIconView.duration,
    value: 1,
  );

  /// How much of the name the soft edge of the writing covers.
  static const _edge = 0.35;

  @override
  void didUpdateWidget(_TabName old) {
    super.didUpdateWidget(old);
    // A closing tab keeps its name while it gets narrow.
    if (!widget.open || old.open) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _writing.value = 1;
    } else {
      _writing.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _writing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _writing,
    builder: (_, name) {
      if (_writing.value == 1) return name!;
      final written =
          TabIconView.comingBack.transform(_writing.value) * (1 + _edge);
      return ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (area) => LinearGradient(
          colors: const [AppColors.primaryForeground, AppColors.transparent],
          stops: [(written - _edge).clamp(0, 1), written.clamp(0, 1)],
        ).createShader(area),
        child: name,
      );
    },
    child: Text(
      widget.name,
      maxLines: 1,
      style: AppText.caption.copyWith(
        color: AppColors.primaryForeground,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}
