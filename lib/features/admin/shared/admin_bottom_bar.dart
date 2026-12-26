import 'package:dashflow/features/admin/attendance/admin_attendance_screen.dart';
import 'package:dashflow/features/admin/dashboard/admin_home_screen.dart';
import 'package:dashflow/features/admin/leaves/admin_leaves_screen.dart';
import 'package:dashflow/features/employees/pages/employees_list_screen.dart';
import 'package:dashflow/features/profile/pages/profile.dart';
import 'package:dashflow/shared/components/tab_shell.dart';
import 'package:flutter/material.dart';
import 'package:dashflow/shared/ui/tab_icon.dart';

/// The app as an admin sees it: the whole team instead of one's own day.
class AdminBottomBarWidget extends StatelessWidget {
  const AdminBottomBarWidget({super.key});

  @override
  Widget build(BuildContext context) => TabShell(
    tabs: const [
      (icon: TabIcon.home, label: 'Home'),
      (icon: TabIcon.people, label: 'Team'),
      (icon: TabIcon.note, label: 'Requests'),
      (icon: TabIcon.calendar, label: 'Attendance'),
      (icon: TabIcon.person, label: 'Profile'),
    ],
    // Only the open page exists, so every tab shows what the others changed.
    builder: (current, open) => switch (current) {
      1 => const EmployeesListScreen(),
      2 => const AdminLeavesScreen(),
      3 => const AdminAttendanceScreen(),
      4 => const ProfilePage(),
      _ => AdminHomeScreen(
        onOpenTeam: () => open(1),
        onOpenRequests: () => open(2),
        onOpenAttendance: () => open(3),
      ),
    },
  );
}
