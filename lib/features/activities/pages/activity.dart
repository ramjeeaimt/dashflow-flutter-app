import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:dashflow/shared/utils/attendance_status.dart';

/// The signed-in user's attendance, one day at a time.
class ActivityPage extends StatefulWidget {
  /// True while this tab is the visible one.
  final bool active;

  const ActivityPage({super.key, this.active = true});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  DateTime _selected = DateUtils.dateOnly(DateTime.now());
  Map<String, Map<String, dynamic>> _byDate = {};
  bool _loading = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(ActivityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  List<DateTime> get _week {
    final monday = DateUtils.addDaysToDate(_selected, 1 - _selected.weekday);
    return List.generate(7, (i) => DateUtils.addDaysToDate(monday, i));
  }

  static String _key(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  Future<void> _load() async {
    final request = ++_request;
    final week = _week;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = await UserSession.load();
      if (session == null) return;
      final records = await ApiService.getAttendanceHistory(
        session.id,
        startDate: _key(week.first),
        endDate: _key(week.last),
      );
      // A newer request (another week) has taken over.
      if (!mounted || request != _request) return;
      setState(() {
        _byDate = {
          for (final r in records.whereType<Map>())
            '${r['date']}'.split('T').first: Map<String, dynamic>.from(r),
        };
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _byDate = {};
        _error = e.toString();
      });
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _select(DateTime date) {
    final monday = _week.first;
    setState(() => _selected = DateUtils.dateOnly(date));
    if (_week.first != monday) _load();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selected.isAfter(now) ? now : _selected,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (picked != null && mounted) _select(picked);
  }

  void _shiftWeek(int weeks) {
    final today = DateUtils.dateOnly(DateTime.now());
    final target = DateUtils.addDaysToDate(_selected, 7 * weeks);
    _select(target.isAfter(today) ? today : target);
  }

  @override
  Widget build(BuildContext context) {
    final record = _byDate[_key(_selected)];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Activity'),
        actions: [
          AppButton(
            'Pick date',
            icon: Iconsax.calendar_1,
            kind: AppButtonKind.soft,
            small: true,
            onPressed: _pickDate,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: AppSpace.tabPage(context),
          children: [
            _buildWeek(),
            SectionHeader(DateFormat('EEEE, d MMMM').format(_selected)),
            ..._buildDayDetails(record),
          ],
        ),
      ),
    );
  }

  Widget _buildWeek() {
    final sunday = _week.last;
    final canGoOn = sunday.isBefore(DateUtils.dateOnly(DateTime.now()));
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.s),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous week',
                onPressed: () => _shiftWeek(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_selected),
                  textAlign: TextAlign.center,
                  style: AppText.section,
                ),
              ),
              IconButton(
                tooltip: 'Next week',
                onPressed: canGoOn ? () => _shiftWeek(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          Row(
            children: [
              for (final date in _week) Expanded(child: _buildDay(date)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDay(DateTime date) {
    final selected = DateUtils.isSameDay(date, _selected);
    final future = date.isAfter(DateTime.now());
    final record = _byDate[_key(date)];
    return DayCell(
      name: DateFormat('E').format(date),
      day: date.day,
      status: record == null ? null : AttendanceStatus.color(record['status']),
      selected: selected,
      enabled: !future,
      onTap: future ? null : () => _select(date),
    );
  }

  List<Widget> _buildDayDetails(Map<String, dynamic>? record) {
    if (_loading) {
      return const [Center(child: AppLoader())];
    }
    if (_error != null) return [EmptyState.error(_error!, onRetry: _load)];
    if (record == null) {
      return const [
        EmptyState(
          icon: Iconsax.calendar_remove,
          title: 'No activity on this day',
        ),
      ];
    }

    final entries = <Widget>[];
    void add(
      String title,
      dynamic time,
      IconData icon,
      Color color, [
      String? note,
    ]) {
      final at = AttendanceStatus.parseTime(record['date'], time);
      if (at == null) return;
      entries.add(
        AppRow(
          leading: IconTile(icon, color: color),
          title: title,
          subtitle: note?.trim(),
          trailing: Text(
            DateFormat('hh:mm a').format(at),
            style: AppText.strong.copyWith(fontFeatures: AppText.digits),
          ),
        ),
      );
    }

    add(
      'Checked in',
      record['checkInTime'],
      Iconsax.login,
      AppColors.success,
      record['location']?.toString(),
    );
    final outings = record['outings'];
    if (outings is List) {
      for (final o in outings.whereType<Map>()) {
        add(
          'Went out',
          o['outTime'],
          Iconsax.export_1,
          AppColors.warning,
          o['reason']?.toString(),
        );
        add('Came back', o['inTime'], Iconsax.import_1, AppColors.info);
      }
    }
    add(
      'Checked out',
      record['checkOutTime'],
      Iconsax.logout,
      AppColors.primary,
    );

    final hours = AttendanceStatus.duration(
      AttendanceStatus.parseTime(record['date'], record['checkInTime']),
      AttendanceStatus.parseTime(record['date'], record['checkOutTime']),
    );
    return [
      AppGroup(
        children: [
          AppRow(
            title: entries.isEmpty || hours == '--'
                ? 'Status'
                : 'Worked $hours',
            trailing: Pill(
              AttendanceStatus.label(record['status']),
              AttendanceStatus.color(record['status']),
            ),
          ),
          ...entries,
        ],
      ),
    ];
  }
}
