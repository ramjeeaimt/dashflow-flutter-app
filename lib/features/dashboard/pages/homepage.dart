import 'dart:async';
import 'dart:math' as math;

import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/activities/pages/attendance_history_page.dart';
import 'package:dashflow/features/activities/pages/location_page.dart';
import 'package:dashflow/features/dashboard/pages/home_page_locations.dart';
import 'package:dashflow/features/dashboard/widgets/home_page_frame.dart';
import 'package:dashflow/features/employees/pages/employees_list_screen.dart';
import 'package:dashflow/features/leaves/pages/leaves_screen.dart';
import 'package:dashflow/features/payslip/pages/payslip_list_screen.dart';
import 'package:dashflow/features/task/task_page.dart';
import 'package:dashflow/features/task/task_status.dart';
import 'package:dashflow/features/wfh/pages/wfh_screen.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:dashflow/shared/utils/attendance_status.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage>
    with WidgetsBindingObserver {
  // Clock-In, Clock-Out, Completed, Off (a day without check-in, such as
  // leave) or Error (today's status could not be loaded).
  String attendanceStatus = "Clock-In";
  String offDayLabel = "";
  DateTime _loadedDay = DateUtils.dateOnly(DateTime.now());
  bool _refreshing = false;
  String? attendanceId;
  String? employeeId;
  bool isLoading = true;

  // User Data
  String userName = "";

  /// How long this person works a day: their own shift, else the opening hours
  /// of the company. Null when neither is filled in.
  Duration? _workDay;
  bool _seesTeam = false;

  DateTime? checkInDateTime;
  DateTime? checkOutDateTime;

  /// This week's records by day, or null while they are not known.
  Map<String, String>? _week;
  List<dynamic>? openTasks; // null while loading
  String? tasksError;
  Map<String, dynamic>? announcement;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Only hours and minutes are shown, so there is no need to redraw every
    // second.
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _tick());
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The location page is open on top of this one: it refreshes on return.
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (state == AppLifecycleState.resumed && onTop) _refresh();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      await Future.wait([
        _fetchAttendanceStatus(),
        _loadTasks(),
        _loadAnnouncement(),
      ]);
    } finally {
      _refreshing = false;
    }
  }

  void _tick() {
    final now = DateTime.now();
    // Past midnight, yesterday's check-in must not stay on screen: checking
    // out against it would change yesterday's record.
    if (!DateUtils.isSameDay(now, _loadedDay)) {
      _loadedDay = DateUtils.dateOnly(now);
      isLoading = true;
      _refresh();
    }
    if (mounted) setState(() {});
  }

  /// Time worked today, still counting while checked in.
  Duration get _worked {
    final start = checkInDateTime;
    if (start == null) return Duration.zero;
    final time = (checkOutDateTime ?? DateTime.now()).difference(start);
    return time.isNegative ? Duration.zero : time;
  }

  static String _hm(Duration d) =>
      '${d.inHours}h ${d.inMinutes.remainder(60).toString().padLeft(2, '0')}m';

  static String _clock(DateTime? time) =>
      time == null ? '--:--' : DateFormat('hh:mm a').format(time);

  static String _dayKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static DateTime get _monday {
    final today = DateUtils.dateOnly(DateTime.now());
    return DateUtils.addDaysToDate(today, 1 - today.weekday);
  }

  Future<void> _fetchAttendanceStatus() async {
    if (!mounted) return;
    // What is on screen stays there during a refresh. The button and the status
    // only wait when there is nothing to show yet, or nothing that still counts.
    final quiet =
        !isLoading &&
        attendanceStatus != "Error" &&
        DateUtils.isSameDay(_loadedDay, DateTime.now());
    if (!quiet) setState(() => isLoading = true);
    try {
      final session = await UserSession.load();
      if (session == null || !mounted) return;
      setState(() {
        employeeId = session.id;
        userName = session.name;
        _seesTeam = session.seesTeam;
      });

      try {
        final attendance = await ApiService.getTodayAttendance(session.id);
        if (mounted) setState(() => _applyAttendance(attendance));
      } catch (e) {
        debugPrint("Today's attendance unavailable: $e");
        if (mounted) setState(() => attendanceStatus = "Error");
      }

      try {
        final records = await ApiService.getAttendanceHistory(
          session.id,
          startDate: _dayKey(_monday),
          endDate: _dayKey(DateTime.now()),
        );
        if (mounted) {
          setState(() {
            // The office hours only count when the person has no shift of their
            // own, which is not known before this answer.
            _workDay = session.workDay;
            for (final r in records.whereType<Map>()) {
              final own = r['employee'];
              if (own is! Map) continue;
              _workDay =
                  UserSession.timeBetween(own['startTime'], own['endTime']) ??
                  _workDay;
              break;
            }
            _week = {
              for (final r in records.whereType<Map>())
                '${r['date']}'.split('T').first: '${r['status']}',
            };
          });
        }
      } catch (e) {
        debugPrint("This week's attendance unavailable: $e");
        if (mounted) setState(() => _week = null);
      }
    } finally {
      if (!quiet && mounted) setState(() => isLoading = false);
    }
  }

  void _applyAttendance(Map<String, dynamic>? attendance) {
    _loadedDay = DateUtils.dateOnly(DateTime.now());
    final checkIn = AttendanceStatus.parseTime(
      attendance?['date'],
      attendance?['checkInTime'],
    );
    final checkOut = AttendanceStatus.parseTime(
      attendance?['date'],
      attendance?['checkOutTime'],
    );
    checkInDateTime = checkIn;
    checkOutDateTime = checkOut;
    attendanceId = attendance?['id']?.toString();
    offDayLabel = "";

    if (attendance == null) {
      attendanceStatus = "Clock-In";
    } else if (checkIn == null) {
      // Leave and absent days have a record without any check-in.
      attendanceStatus = "Off";
      offDayLabel = AttendanceStatus.label(attendance['status']);
    } else if (checkOut == null) {
      attendanceStatus = "Clock-Out";
    } else {
      attendanceStatus = "Completed";
    }
  }

  Future<void> _loadTasks() async {
    try {
      final session = await UserSession.load();
      final companyId = session?.companyId;
      if (session == null || companyId == null) {
        if (mounted) setState(() => openTasks = []);
        return;
      }
      final tasks = await ApiService.fetchTasksByCompany(companyId);
      final mine = tasks
          .whereType<Map>()
          .where(
            (t) =>
                isTaskOf(session.id, t) && TaskStatus.of(t) != TaskStatus.done,
          )
          .toList();
      if (!mounted) return;
      setState(() {
        openTasks = mine;
        tasksError = null;
      });
    } catch (e) {
      if (mounted) setState(() => tasksError = e.toString());
    }
  }

  Future<void> _loadAnnouncement() async {
    try {
      final all = await ApiService.getAnnouncements();
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final current = all.whereType<Map>().where((a) {
        final expires = a['expiresOn']?.toString() ?? '';
        return expires.isEmpty || expires.compareTo(today) >= 0;
      });
      if (!mounted) return;
      setState(() {
        announcement = current.isEmpty
            ? null
            : Map<String, dynamic>.from(current.first);
      });
    } catch (e) {
      // Not worth an error on the home page; the banner just stays away.
      debugPrint('Announcements unavailable: $e');
    }
  }

  void _openTasks([String? taskId]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskPage(focusTaskId: taskId)),
    );
    if (mounted) _loadTasks();
  }

  void _openAttendanceHistory() {
    if (employeeId == null) {
      showMessage(context, 'Loading your profile, please wait.');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AttendanceHistoryPage(employeeId: employeeId!, userName: userName),
      ),
    );
  }

  Future<void> _handleAttendanceClick() async {
    if (employeeId == null) {
      showMessage(context, 'Loading your profile, please wait.');
      return;
    }
    if (attendanceStatus == "Error") {
      _refresh();
      return;
    }
    if (attendanceStatus == "Completed" || attendanceStatus == "Off") return;

    final checkingOut = attendanceStatus == "Clock-Out";
    if (checkingOut) {
      final sure = await confirmAction(
        context,
        title: 'End work day?',
        message:
            'You have worked ${_hm(_worked)}. You cannot check in again today.',
        action: 'Check out',
      );
      if (!sure || !mounted) return;
    }

    // Set loading so it cannot be tapped twice while the permission is read.
    setState(() => isLoading = true);
    final permission = await Geolocator.checkPermission();
    if (!mounted) return;
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      final goOn = await showAppSheet<bool>(
        context,
        (_) => const LocationPermissionSheet(),
      );
      if (!mounted) return;
      if (goOn != true) {
        setState(() => isLoading = false);
        return;
      }
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LocationConfirmPage(
          isCheckIn: !checkingOut,
          employeeId: employeeId,
          attendanceId: attendanceId,
        ),
      ),
    );
    await _fetchAttendanceStatus();
    if (checkingOut && attendanceStatus == "Completed" && mounted) {
      showMessage(context, 'Work day complete. You worked ${_hm(_worked)}.');
    }
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final note = announcement;
    return HomePageFrame(
      userName: userName,
      onRefresh: _refresh,
      top: _buildToday(),
      children: [
        _buildShortcuts(),
        if (note != null) _buildAnnouncement(note),
        _buildWeek(),
        _buildTasks(),
      ],
    );
  }

  /// Today's attendance and the button that changes it.
  Widget _buildToday() {
    final (String status, Color color) = switch (attendanceStatus) {
      "Clock-Out" => ('Working', AppColors.success),
      "Completed" => ('Day complete', AppColors.success),
      "Off" => (offDayLabel, AppColors.warning),
      "Error" => ('Not available', AppColors.error),
      _ when isLoading => ('Loading...', AppColors.mutedForeground),
      _ => ('Not checked in', AppColors.warning),
    };
    final String? note = switch (attendanceStatus) {
      "Off" => 'Today is already marked, so there is nothing to do.',
      "Error" => "Could not load today's attendance.",
      _ => null,
    };
    final String? button = switch (attendanceStatus) {
      "Clock-Out" => 'Check out',
      "Error" => 'Try again',
      "Clock-In" => 'Check in',
      _ => null,
    };
    final full = _workDay;
    return HomeCard(
      title: DateFormat('EEEE, d MMM').format(DateTime.now()),
      badge: Pill(status, color, solid: color == AppColors.success),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeProgress(
            value: full == null
                ? 0
                : math.min(1, _worked.inSeconds / full.inSeconds),
            color: attendanceStatus == "Completed"
                ? AppColors.success
                : AppColors.primary,
            number: _hm(_worked),
            caption: full == null ? 'worked' : 'of ${_short(full)}',
            facts: [
              HomeFact(
                Icons.login_rounded,
                AppColors.success,
                'In time',
                _clock(checkInDateTime),
                bold: true,
              ),
              HomeFact(
                Icons.logout_rounded,
                AppColors.warning,
                'Out time',
                _clock(checkOutDateTime),
                bold: true,
              ),
            ],
          ),
          if (note != null) ...[Gap.l, InlineNote(note, color: color)],
          if (button != null) ...[
            Gap.l,
            SizedBox(
              height: AppSize.controlMedium,
              child: AppButton(
                button,
                busy: isLoading,
                onPressed: _handleAttendanceClick,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _short(Duration d) =>
      d.inMinutes % 60 == 0 ? '${d.inHours}h' : _hm(d);

  Widget _buildShortcuts() => HomeShortcuts([
    // Five fit in a row. Attendance also opens from "This week" below.
    if (!_seesTeam)
      (
        icon: Iconsax.calendar_tick5,
        color: AppColors.primary,
        label: 'Attendance',
        onTap: _openAttendanceHistory,
      ),
    (
      icon: Iconsax.calendar_edit5,
      color: AppColors.accent,
      label: 'Leave',
      onTap: () => _open(const LeaveScreen()),
    ),
    (
      icon: Iconsax.house_25,
      color: AppColors.info,
      label: 'WFH',
      onTap: () => _open(const WfhScreen()),
    ),
    (
      icon: Iconsax.task_square5,
      color: AppColors.warning,
      label: 'Tasks',
      onTap: _openTasks,
    ),
    (
      icon: Iconsax.receipt_25,
      color: AppColors.success,
      label: 'Payslips',
      onTap: () => _open(const PayslipListScreen()),
    ),
    if (_seesTeam)
      (
        icon: Iconsax.people5,
        color: AppColors.primary,
        label: 'Team',
        onTap: () => _open(const EmployeesListScreen()),
      ),
  ]);

  Widget _buildAnnouncement(Map<String, dynamic> note) {
    final title = note['title']?.toString() ?? 'Announcement';
    final body = note['body']?.toString() ?? '';
    return AppGroup(
      shadow: false,
      children: [
        AppRow(
          leading: const IconTile(
            Icons.campaign_rounded,
            color: AppColors.warning,
            round: true,
          ),
          title: title,
          subtitle: body,
          chevron: true,
          onTap: () => showAppSheet<void>(
            context,
            (_) => AppSheet(
              title: title,
              children: [Text(body, style: AppText.body)],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTasks() {
    final tasks = openTasks;
    final String? message = tasksError != null
        ? tasksError!
        : tasks == null
        ? 'Loading...'
        : tasks.isEmpty
        ? 'Nothing pending. You are all caught up.'
        : null;
    if (message != null) {
      return HomeCard.message(
        'My tasks',
        message,
        action: 'See all',
        onAction: _openTasks,
      );
    }
    return HomeCard(
      title: 'My tasks',
      action: 'See all',
      onAction: _openTasks,
      rows: true,
      child: Column(
        children: [for (final task in tasks!.take(3)) _taskRow(task)],
      ),
    );
  }

  Widget _taskRow(dynamic task) {
    final raw = (task['dueDate'] ?? task['deadline'])?.toString();
    final due = raw == null ? null : DateTime.tryParse(raw)?.toLocal();
    final overdue = due != null && due.isBefore(DateTime.now());
    final priority = task['priority']?.toString() ?? '';
    final color = AppColors.priorityColor(priority);
    return AppRow(
      leading: IconTile(Iconsax.task_square5, color: color, round: true),
      title: task['title']?.toString() ?? 'Untitled task',
      subtitle: due == null
          ? 'No due date'
          : 'Due ${DateFormat('d MMM, hh:mm a').format(due)}',
      trailing: overdue
          ? const Pill('Overdue', AppColors.error)
          : priority.isEmpty
          ? null
          : Pill(UserSession.titleCase(priority), color),
      onTap: () => _openTasks(task['id']?.toString()),
    );
  }

  Widget _buildWeek() {
    final week = _week;
    if (week == null) {
      return HomeCard.message(
        'This week',
        isLoading ? 'Loading...' : 'Attendance is not available.',
        action: 'History',
        onAction: _openAttendanceHistory,
      );
    }
    final today = DateUtils.dateOnly(DateTime.now());
    return HomeCard(
      title: 'This week',
      action: 'History',
      onAction: _openAttendanceHistory,
      rows: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s),
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _weekDay(
                  DateUtils.addDaysToDate(_monday, i),
                  today,
                  week,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _weekDay(DateTime date, DateTime today, Map<String, String> week) {
    final status = week[_dayKey(date)];
    return DayCell(
      name: DateFormat('E').format(date),
      day: date.day,
      status: status == null ? null : AttendanceStatus.color(status),
      selected: date == today,
      enabled: !date.isAfter(today),
      semanticLabel:
          '${DateFormat('EEEE').format(date)}: '
          '${status == null ? 'no record' : AttendanceStatus.label(status)}',
    );
  }
}
