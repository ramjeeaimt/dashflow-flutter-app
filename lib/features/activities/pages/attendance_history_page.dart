import 'package:flutter/material.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:dashflow/shared/utils/attendance_status.dart';
import 'package:intl/intl.dart';
import 'package:iconsax/iconsax.dart';

class AttendanceHistoryPage extends StatefulWidget {
  final String employeeId;
  final String userName;

  const AttendanceHistoryPage({
    super.key,
    required this.employeeId,
    required this.userName,
  });

  @override
  State<AttendanceHistoryPage> createState() => _AttendanceHistoryPageState();
}

class _AttendanceHistoryPageState extends State<AttendanceHistoryPage> {
  bool isLoading = true;
  List<dynamic> _monthRecords = [];
  String? _error;
  int _request = 0;

  /// The filter is applied here, because "Present" covers several of the
  /// server's statuses.
  List<dynamic> get attendanceList => _monthRecords
      .where((r) => AttendanceStatus.matches(r['status'], selectedStatus))
      .toList();

  DateTime selectedMonth = DateTime.now();
  String selectedStatus = 'all';

  static const _statusOptions = {
    'all': 'All statuses',
    'present': 'Present',
    'absent': 'Absent',
    'late': 'Late',
    'half-day': 'Half Day',
    'leave': 'On Leave',
    'wfh': 'Work From Home',
  };

  @override
  void initState() {
    super.initState();
    _fetchAttendance();
  }

  Future<void> _fetchAttendance() async {
    final request = ++_request;
    setState(() {
      isLoading = true;
      _error = null;
    });

    try {
      final startDate = DateTime(selectedMonth.year, selectedMonth.month, 1);
      final endDate = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);

      final startStr = DateFormat('yyyy-MM-dd').format(startDate);
      final endStr = DateFormat('yyyy-MM-dd').format(endDate);

      final data = await ApiService.getAttendanceHistory(
        widget.employeeId,
        startDate: startStr,
        endDate: endStr,
      );
      // Another month may have been picked in the meantime.
      if (!mounted || request != _request) return;
      setState(() => _monthRecords = data);
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _monthRecords = [];
        _error = e.toString();
      });
    } finally {
      if (mounted && request == _request) setState(() => isLoading = false);
    }
  }

  void _setMonth(DateTime month) {
    if (month.month == selectedMonth.month &&
        month.year == selectedMonth.year) {
      return;
    }
    setState(() => selectedMonth = month);
    _fetchAttendance();
  }

  void _stepMonth(int by) =>
      _setMonth(DateTime(selectedMonth.year, selectedMonth.month + by));

  Future<void> _selectMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Select month',
    );
    if (picked != null && mounted) _setMonth(picked);
  }

  String _count(String filter) => _monthRecords
      .where((r) => AttendanceStatus.matches(r['status'], filter))
      .length
      .toString();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isThisMonth =
        selectedMonth.year == now.year && selectedMonth.month == now.month;
    final records = attendanceList;
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance')),
      body: Column(
        children: [
          Padding(
            padding: AppSpace.pageTop,
            child: Row(
              children: [
                Expanded(
                  child: PeriodPicker(
                    label: DateFormat('MMM yyyy').format(selectedMonth),
                    unit: 'month',
                    onPick: _selectMonth,
                    onPrevious: () => _stepMonth(-1),
                    onNext: isThisMonth ? null : () => _stepMonth(1),
                  ),
                ),
                Gap.s,
                FilterMenu(
                  tooltip: 'Filter by status',
                  options: _statusOptions,
                  selected: selectedStatus,
                  onChanged: (v) => setState(() => selectedStatus = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppListBody(
              onRefresh: _fetchAttendance,
              loading: isLoading,
              error: _error,
              empty: _monthRecords.isEmpty
                  ? const EmptyState(
                      icon: Iconsax.calendar_remove,
                      title: 'No attendance in this month',
                    )
                  : null,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.l),
                    child: StatStrip([
                      (_count('present'), 'Present', AppColors.success),
                      (_count('wfh'), 'Home', AppColors.info),
                      (_count('late'), 'Late', AppColors.warning),
                      (_count('absent'), 'Absent', AppColors.error),
                    ]),
                  ),
                ),
                if (records.isEmpty)
                  const SliverToBoxAdapter(
                    child: EmptyState(
                      icon: Icons.tune_rounded,
                      title: 'No day with this status',
                    ),
                  )
                else
                  AppSliverGroup(
                    count: records.length,
                    builder: (_, i) => _buildRow(records[i]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(dynamic item) {
    final day = '${item['date']}'.split('T').first;
    final date = DateTime.tryParse(day);
    final checkIn = AttendanceStatus.parseTime(day, item['checkInTime']);
    final checkOut = AttendanceStatus.parseTime(day, item['checkOutTime']);
    final status = item['status'] ?? 'present';
    String time(DateTime t) => DateFormat('hh:mm a').format(t);
    final hours = AttendanceStatus.duration(checkIn, checkOut);

    return AppRow(
      leading: SizedBox(
        width: AppSize.controlSmall,
        child: Column(
          children: [
            Text(date == null ? '--' : '${date.day}', style: AppText.section),
            Text(
              date == null ? '' : DateFormat('E').format(date),
              style: AppText.caption,
            ),
          ],
        ),
      ),
      title: checkIn == null
          ? 'No check-in'
          : hours == '--'
          ? DateUtils.isSameDay(date, DateTime.now())
                ? 'Working'
                : 'No check-out'
          : hours,
      titleStyle: AppText.strong.copyWith(
        color: checkIn == null ? AppColors.mutedForeground : null,
        fontFeatures: AppText.digits,
      ),
      subtitle: checkIn == null
          ? null
          : checkOut == null
          ? 'In at ${time(checkIn)}'
          : '${time(checkIn)} – ${time(checkOut)}',
      trailing: Pill(
        AttendanceStatus.label(status),
        AttendanceStatus.color(status),
      ),
    );
  }
}
