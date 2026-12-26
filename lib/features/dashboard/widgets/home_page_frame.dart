import 'package:dashflow/company/pages/notifications_page.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';

/// The look of a home page: a greeting on the brand colour, which runs on
/// behind the [top] card, and the other cards below.
class HomePageFrame extends StatelessWidget {
  final String userName;
  final Future<void> Function() onRefresh;
  final Widget top;
  final List<Widget> children;
  const HomePageFrame({
    super.key,
    required this.userName,
    required this.onRefresh,
    required this.top,
    required this.children,
  });

  static String get _greeting => switch (DateTime.now().hour) {
    < 12 => 'Good morning',
    < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      // The brand colour goes on below the bar, behind the first card.
      flexibleSpace: const BrandBackdrop(),
      foregroundColor: AppColors.primaryForeground,
      toolbarHeight: AppSize.homeToolbar,
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(
        systemNavigationBarColor: AppColors.background,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      title: Row(
        children: [
          Avatar(userName, onBrand: true),
          Gap.m,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting,
                  style: AppText.caption.tint(AppColors.onBrandMuted),
                ),
                Text(
                  userName.isEmpty ? 'Welcome' : userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.tint(AppColors.primaryForeground),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        AppIconButton(
          Iconsax.notification5,
          tooltip: 'Notifications',
          onBrand: true,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NotificationsPage()),
          ),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: AppSize.hero,
              child: BrandBackdrop(rounded: true),
            ),
            Padding(
              padding: AppSpace.page,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  top,
                  for (final child in children) ...[Gap.m, child],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The card every part of a home page sits in: a title, something on its right
/// (a [badge] or a link) and the content. [rows] run to the edges of the card.
class HomeCard extends StatelessWidget {
  final String title;
  final Widget? badge;
  final String? action;
  final VoidCallback? onAction;
  final bool rows;
  final Widget child;
  const HomeCard({
    super.key,
    required this.title,
    this.badge,
    this.action,
    this.onAction,
    this.rows = false,
    required this.child,
  });

  /// [HomeCard] with one line of text, such as why there is nothing to show.
  HomeCard.message(
    this.title,
    String text, {
    super.key,
    this.action,
    this.onAction,
  }) : badge = null,
       rows = false,
       child = Text(text, style: AppText.secondary);

  @override
  Widget build(BuildContext context) => AppCard(
    shadow: false,
    padding: EdgeInsets.only(bottom: rows ? AppSpace.xs : AppSpace.l),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpace.l, right: AppSpace.s),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSize.control),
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
                if (badge != null) ...[Gap.s, badge!, Gap.s],
                if (action != null)
                  TextButton(onPressed: onAction, child: Text(action!)),
              ],
            ),
          ),
        ),
        Padding(
          padding: rows
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: AppSpace.l),
          child: child,
        ),
      ],
    ),
  );
}

/// A ring that shows how far today is, with two facts next to it.
class HomeProgress extends StatelessWidget {
  final double value;
  final Color color;
  final String number;
  final String caption;
  final List<HomeFact> facts;
  const HomeProgress({
    super.key,
    required this.value,
    required this.color,
    required this.number,
    required this.caption,
    required this.facts,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Row(
      children: [
        ProgressRing(
          value: value,
          color: color,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(number, style: AppText.number),
              Text(caption, style: AppText.caption),
            ],
          ),
        ),
        Gap.xxl,
        // Narrow phones need the room for the facts themselves.
        if (width >= 350) ...const [Gap.xxl, Gap.xl, Gap.s],
        if (width >= 380) Gap.m,
        Expanded(
          child: Column(
            children: [
              for (final (i, fact) in facts.indexed) ...[
                if (i > 0) Gap.m,
                fact,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// An icon with a small label over its value.
class HomeFact extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final bool bold;
  const HomeFact(
    this.icon,
    this.color,
    this.label,
    this.value, {
    super.key,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconTile(
        icon,
        color: color,
        round: true,
        size: AppSize.controlSmall,
        bold: bold,
      ),
      Gap.m,
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label, style: AppText.caption),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppText.strong.copyWith(fontFeatures: AppText.digits),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// One icon of [HomeShortcuts].
typedef HomeShortcut = ({
  IconData icon,
  Color color,
  String label,
  VoidCallback onTap,
});

/// The ways into the rest of the app, in one row.
class HomeShortcuts extends StatelessWidget {
  final List<HomeShortcut> items;
  const HomeShortcuts(this.items, {super.key});

  @override
  Widget build(BuildContext context) => AppCard(
    shadow: false,
    padding: const EdgeInsets.all(AppSpace.xs),
    child: Row(
      children: [for (final item in items) Expanded(child: _buildItem(item))],
    ),
  );

  Widget _buildItem(HomeShortcut item) => InkWell(
    borderRadius: AppRadius.l,
    onTap: item.onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.m),
      child: Column(
        children: [
          IconTile(item.icon, color: item.color, round: true),
          Gap.s,
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.label,
              maxLines: 1,
              style: AppText.caption.tint(AppColors.foreground),
            ),
          ),
        ],
      ),
    ),
  );
}
