import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/employees/models/employee_model.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:dashflow/shared/utils/attendance_status.dart';
import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';

/// One person on one day. [record] is null when the server has nothing.
typedef _Entry = ({String name, Map<String, dynamic>? record});

/// Who came in on a day, for the whole team.
class AdminAttendanceScreen extends StatefulWidget {
  const AdminAttendanceScreen({super.key});

  @override
  State<AdminAttendanceScreen> createState() => _AdminAttendanceScreenState();
}

class _AdminAttendanceScreenState extends State<AdminAttendanceScreen> {
  DateTime _day = DateUtils.dateOnly(DateTime.now());
  List<_Entry> _entries = [];
  String _search = '';
  int? _filter;
  bool _loading = true;
  String? _error;
  int _request = 0;

  static const _present = 0, _late = 1, _home = 2, _away = 3;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await UserSession.load();
      final [records, people] = await Future.wait([
        ApiService.getTeamAttendance(
          session?.companyId,
          DateFormat('yyyy-MM-dd').format(_day),
        ),
        ApiService.getEmployees(),
      ]);
      // Another day may have been picked in the meantime.
      if (!mounted || request != _request) return;
      setState(() => _entries = _merge(records, people));
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  /// Everyone with a record, then everyone else on the team.
  static List<_Entry> _merge(List<dynamic> records, List<dynamic> people) {
    final seen = <String>{};
    final entries = <_Entry>[];
    for (final raw in records.whereType<Map>()) {
      final record = Map<String, dynamic>.from(raw);
      seen.add('${record['employeeId']}');
      entries.add((
        name: StaffRequest.personName(record['employee']),
        record: record,
      ));
    }
    for (final raw in people.whereType<Map>()) {
      final person = EmployeeModel.fromJson(Map<String, dynamic>.from(raw));
      if (!seen.contains(person.id)) {
        entries.add((name: person.fullName, record: null));
      }
    }
    return entries;
  }

  static int _groupOf(_Entry entry) {
    final record = entry.record;
    if (record == null || record['checkInTime'] == null) return _away;
    final status = record['status'];
    if (AttendanceStatus.isWfh(status)) return _home;
    return AttendanceStatus.matches(status, 'late') ? _late : _present;
  }

  String _count(int group) =>
      '${_entries.where((e) => _groupOf(e) == group).length}';

  void _setDay(DateTime day) {
    if (DateUtils.isSameDay(day, _day)) return;
    setState(() => _day = DateUtils.dateOnly(day));
    _load();
  }

  Future<void> _pickDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) _setDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.isSameDay(_day, DateTime.now());
    final search = _search.trim().toLowerCase();
    final shown = [
      for (final e in _entries)
        if ((_filter == null || _groupOf(e) == _filter) &&
            e.name.toLowerCase().contains(search))
          e,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance')),
      body: Column(
        children: [
          Padding(
            padding: AppSpace.pageTop,
            child: Column(
              children: [
                PeriodPicker(
                  label: today
                      ? 'Today, ${DateFormat('d MMM').format(_day)}'
                      : DateFormat('E, d MMM yyyy').format(_day),
                  unit: 'day',
                  onPick: _pickDay,
                  onPrevious: () => _setDay(DateUtils.addDaysToDate(_day, -1)),
                  onNext: today
                      ? null
                      : () => _setDay(DateUtils.addDaysToDate(_day, 1)),
                ),
                Gap.s,
                SearchField(
                  hint: 'Search name',
                  onChanged: (v) => setState(() => _search = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppListBody(
              onRefresh: _load,
              loading: _loading,
              error: _error,
              empty: _entries.isEmpty
                  ? const EmptyState(
                      icon: Iconsax.calendar_remove,
                      title: 'Nobody to show',
                    )
                  : null,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.l),
                    child: StatStrip(
                      [
                        (_count(_present), 'On time', AppColors.success),
                        (_count(_late), 'Late', AppColors.warning),
                        (_count(_home), 'Home', AppColors.info),
                        (_count(_away), 'Not in', AppColors.error),
                      ],
                      selected: _filter,
                      onTap: (i) =>
                          setState(() => _filter = _filter == i ? null : i),
                    ),
                  ),
                ),
                if (shown.isEmpty)
                  const SliverToBoxAdapter(
                    child: EmptyState(
                      icon: Icons.person_search_outlined,
                      title: 'Nobody found',
                    ),
                  )
                else
                  AppSliverGroup(
                    count: shown.length,
                    builder: (_, i) => _buildRow(shown[i]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _time(DateTime? time) =>
      time == null ? '--:--' : DateFormat('hh:mm a').format(time);

  static (DateTime?, DateTime?) _times(Map<String, dynamic>? record) => (
    AttendanceStatus.parseTime(record?['date'], record?['checkInTime']),
    AttendanceStatus.parseTime(record?['date'], record?['checkOutTime']),
  );

  Widget _buildRow(_Entry entry) {
    final record = entry.record;
    final (checkIn, checkOut) = _times(record);
    return AppRow(
      leading: Avatar(entry.name),
      title: entry.name,
      subtitle: checkIn == null
          ? 'No check-in'
          : checkOut == null
          ? 'In at ${_time(checkIn)}'
          : '${_time(checkIn)} – ${_time(checkOut)}',
      trailing: record == null
          ? null
          : Pill(
              AttendanceStatus.label(record['status']),
              AttendanceStatus.color(record['status']),
            ),
      onTap: record == null ? null : () => _showDetails(entry.name, record),
    );
  }

  void _showDetails(String name, Map<String, dynamic> record) {
    final (checkIn, checkOut) = _times(record);
    final place = record['location']?.toString() ?? '';
    final notes = record['notes']?.toString() ?? '';
    showAppSheet<void>(
      context,
      (_) => AppSheet(
        title: name,
        subtitle: DateFormat('EEEE, d MMM yyyy').format(_day),
        badge: Pill(
          AttendanceStatus.label(record['status']),
          AttendanceStatus.color(record['status']),
        ),
        children: [
          const Divider(),
          Gap.s,
          AppField('In time', _time(checkIn)),
          AppField('Out time', _time(checkOut)),
          AppField('Worked', AttendanceStatus.duration(checkIn, checkOut)),
          if (place.isNotEmpty) AppField('Place', place),
          if (notes.isNotEmpty) AppField('Notes', notes),
        ],
      ),
    );
  }
}
