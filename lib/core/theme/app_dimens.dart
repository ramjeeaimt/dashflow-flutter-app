import 'package:dashflow/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Distances. Screens use these, so the whole app gets roomier or tighter by
/// changing a number here.
class AppSpace {
  AppSpace._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double s = 8;
  static const double m = 10;
  static const double l = 14;
  static const double xl = 18;
  static const double xxl = 24;

  /// Around the content of a page.
  static const page = EdgeInsets.fromLTRB(l, s, l, xxl);

  /// [page] for a list that runs on to the bottom edge of the screen.
  static EdgeInsets tabPage(BuildContext context) =>
      page + EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom);

  /// Around something fixed between the app bar and a list.
  static const pageTop = EdgeInsets.fromLTRB(l, s, l, m);
  static const card = EdgeInsets.all(l);
}

/// An empty space between two widgets, in a row or a column.
class Gap {
  Gap._();

  static const xs = SizedBox.square(dimension: AppSpace.xs);
  static const s = SizedBox.square(dimension: AppSpace.s);
  static const m = SizedBox.square(dimension: AppSpace.m);
  static const l = SizedBox.square(dimension: AppSpace.l);
  static const xl = SizedBox.square(dimension: AppSpace.xl);
  static const xxl = SizedBox.square(dimension: AppSpace.xxl);
}

/// How round corners are.
class AppRadius {
  AppRadius._();

  static final s = BorderRadius.circular(8);
  static final m = BorderRadius.circular(12);
  static final l = BorderRadius.circular(18);
  static final xl = BorderRadius.circular(24);
  static final pill = BorderRadius.circular(100);
  static const sheet = BorderRadius.vertical(top: Radius.circular(26));
  static const header = BorderRadius.vertical(bottom: Radius.circular(28));
}

/// Heights and icon sizes.
class AppSize {
  AppSize._();

  static const double control = 48;
  static const double controlMedium = 40;
  static const double controlSmall = 36;
  static const double row = 60;
  static const double tile = 40;
  static const double toolbar = 56;
  static const double homeToolbar = 64;
  static const double tabIcon = 24;

  /// The buttons of the bottom bar, and the open one with its name.
  static const double tabCircle = 44;
  static const double tabCircleSmall = 38;
  static const double tabPill = 120;
  static const double hero = 88;

  /// The logo while the app starts: as large as in the native launch screen.
  static const double splashLogo = 96;
  static const double splashLogoLarge = 124;
  static const double iconLarge = 22;
  static const double icon = 20;
  static const double iconSmall = 17;
}

class AppShadow {
  AppShadow._();

  static const card = [
    BoxShadow(color: AppColors.shadow, blurRadius: 14, offset: Offset(0, 4)),
  ];

  /// Wide and faint: a card without a visible edge.
  static const soft = [
    BoxShadow(
      color: AppColors.shadowSoft,
      blurRadius: 22,
      offset: Offset(0, 5),
    ),
  ];
  static const raised = [
    BoxShadow(
      color: AppColors.shadowStrong,
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];
}
