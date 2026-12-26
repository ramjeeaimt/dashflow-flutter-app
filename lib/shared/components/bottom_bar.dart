import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/activities/pages/activity.dart';
import 'package:dashflow/features/admin/shared/admin_bottom_bar.dart';
import 'package:dashflow/features/dashboard/pages/homepage.dart';
import 'package:dashflow/features/profile/pages/profile.dart';
import 'package:dashflow/shared/components/tab_shell.dart';
import 'package:flutter/material.dart';
import 'package:dashflow/shared/ui/tab_icon.dart';

/// Where a signed-in person starts, after signing in and after a restart.
Widget homeFor(UserSession? session) => session?.isAdmin ?? false
    ? const AdminBottomBarWidget()
    : const BottomBarWidget();

class BottomBarWidget extends StatelessWidget {
  const BottomBarWidget({super.key});

  @override
  Widget build(BuildContext context) => TabShell(
    tabs: const [
      (icon: TabIcon.home, label: 'Home'),
      (icon: TabIcon.clock, label: 'Activity'),
      (icon: TabIcon.person, label: 'Profile'),
    ],
    builder: (current, _) => IndexedStack(
      index: current,
      children: [
        const DashboardPage(),
        // Reloads each time the tab is opened, so a check-in made on the
        // home tab shows up here.
        ActivityPage(active: current == 1),
        const ProfilePage(),
      ],
    ),
  );
}
