import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/admin/settings/admin_access_control_screen.dart';
import 'package:dashflow/features/dashboard/pages/homepage.dart';
import 'package:dashflow/features/dashboard/widgets/home_page_frame.dart';
import 'package:dashflow/features/employees/pages/add_employee_sheet.dart';
import 'package:dashflow/features/requests/request_list.dart';
import 'package:dashflow/features/requests/request_sheet.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/features/task/task_page.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';

/// How the team is doing today, and what waits for the admin.
class AdminHomeScreen extends StatefulWidget {
  final VoidCallback onOpenTeam;
  final VoidCallback onOpenRequests;
  final VoidCallback onOpenAttendance;
  const AdminHomeScreen({
    super.key,
    required this.onOpenTeam,
    required this.onOpenRequests,
    required this.onOpenAttendance,
  });

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  String _userName = '';
  bool _loading = true;
  String? _error;

  // Null while a number is not known.
  int? _team;
  int? _present;
  int? _onLeave;
  List<StaffRequest>? _leaves;
  List<StaffRequest>? _fromHome;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final session = await UserSession.load();
    if (session == null || !mounted) return;
    setState(() => _userName = session.name);

    // One failed number must not take the others off the screen.
    Future<void> part<T>(Future<T> request, void Function(T) show) async {
      try {
        final data = await request;
        if (mounted) setState(() => show(data));
      } catch (e) {
        if (mounted) setState(() => _error = e.toString());
      }
    }

    List<StaffRequest> pending(List<dynamic> data, {required bool leave}) =>
        StaffRequest.parse(
          data,
          leave: leave,
        ).where((r) => r.status == RequestStatus.pending).toList();
    final company = session.companyId;
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());

    await Future.wait([
      part(ApiService.getEmployees(), (list) => _team = list.length),
      part(ApiService.getTeamAttendance(company, today), (records) {
        final day = records.whereType<Map>();
        _present = day.where((r) => r['checkInTime'] != null).length;
        _onLeave = day.where((r) => '${r['status']}' == 'leave').length;
      }),
      part(
        ApiService.getTeamLeaves(),
        (list) => _leaves = pending(list, leave: true),
      ),
      part(
        ApiService.getTeamWorkFromHomeRequests(company),
        (list) => _fromHome = pending(list, leave: false),
      ),
    ]);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addEmployee() async {
    final added = await showAppSheet<bool>(
      context,
      (_) => const AddEmployeeSheet(),
    );
    if (added != true || !mounted) return;
    showMessage(context, 'Employee added.');
    _load();
  }

  Future<void> _openRequest(StaffRequest request) async {
    final changed = await showRequest(context, request, team: true);
    if (changed && mounted) _load();
  }

  Future<void> _push(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) _load();
  }

  static String _number(int? value) => value == null ? '–' : '$value';

  @override
  Widget build(BuildContext context) => HomePageFrame(
    userName: _userName,
    onRefresh: _load,
    top: _buildToday(),
    children: [
      if (_error != null) InlineNote(_error!),
      HomeShortcuts([
        (
          icon: Icons.person_add_rounded,
          color: AppColors.primary,
          label: 'Add person',
          onTap: _addEmployee,
        ),
        (
          icon: Iconsax.task_square5,
          color: AppColors.warning,
          label: 'Tasks',
          onTap: () => _push(const TaskPage()),
        ),
        (
          icon: Iconsax.key5,
          color: AppColors.accent,
          label: 'Access',
          onTap: () => _push(const AdminAccessControlScreen()),
        ),
        (
          icon: Icons.account_box_rounded,
          color: AppColors.success,
          label: 'My day',
          onTap: () => _push(const DashboardPage()),
        ),
      ]),
      _buildWaiting(),
    ],
  );

  Widget _buildToday() {
    final team = _team;
    final present = _present;
    return HomeCard(
      title: DateFormat('EEEE, d MMM').format(DateTime.now()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeProgress(
            value: team == null || team == 0 || present == null
                ? 0
                : (present / team).clamp(0, 1),
            color: AppColors.success,
            number: _number(present),
            caption: 'of ${_number(team)} in',
            facts: [
              HomeFact(
                Iconsax.people5,
                AppColors.primary,
                'Team',
                _number(team),
              ),
              HomeFact(
                Iconsax.calendar_edit5,
                AppColors.accent,
                'On leave',
                _number(_onLeave),
              ),
            ],
          ),
          Gap.l,
          Row(
            children: [
              Expanded(
                child: AppButton(
                  'Team',
                  kind: AppButtonKind.soft,
                  onPressed: widget.onOpenTeam,
                ),
              ),
              Gap.m,
              Expanded(
                child: AppButton(
                  'Attendance',
                  onPressed: widget.onOpenAttendance,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWaiting() {
    final waiting = [...?_leaves, ...?_fromHome]
      ..sort((a, b) => a.start.compareTo(b.start));
    if (waiting.isEmpty) {
      return HomeCard.message(
        'Waiting for approval',
        _loading
            ? 'Loading...'
            : _leaves == null || _fromHome == null
            ? 'Requests are not available.'
            : 'Nothing is waiting for you.',
        action: 'See all',
        onAction: widget.onOpenRequests,
      );
    }
    return HomeCard(
      title: 'Waiting for approval',
      action: 'See all',
      onAction: widget.onOpenRequests,
      rows: true,
      child: Column(
        children: [
          for (final request in waiting.take(5))
            RequestRow(request, team: true, onTap: () => _openRequest(request)),
          if (waiting.length > 5) ...[
            Text(
              '${waiting.length - 5} more in Requests',
              style: AppText.caption,
            ),
            Gap.m,
          ],
        ],
      ),
    );
  }
}
