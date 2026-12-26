import 'package:dashflow/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// The attendance statuses the server stores: present, absent, leave, half-day,
/// early_departure, late, early_checkin and wfh.
class AttendanceStatus {
  static String _key(dynamic raw) =>
      raw.toString().trim().toLowerCase().replaceAll('_', '-');

  static String label(dynamic raw) {
    switch (_key(raw)) {
      case 'present':
        return 'Present';
      case 'absent':
        return 'Absent';
      case 'leave':
        return 'On Leave';
      case 'half-day':
        return 'Half Day';
      case 'late':
        return 'Late';
      case 'early-checkin':
        return 'Early Check-in';
      case 'early-departure':
        return 'Left Early';
      case 'wfh':
        return 'Work From Home';
      default:
        return raw?.toString() ?? '--';
    }
  }

  static Color color(dynamic raw) {
    switch (_key(raw)) {
      case 'present':
      case 'early-checkin':
        return AppColors.success;
      case 'absent':
        return AppColors.error;
      case 'late':
      case 'early-departure':
        return AppColors.warning;
      case 'half-day':
        return AppColors.accent;
      case 'wfh':
        return AppColors.info;
      default:
        return AppColors.primary;
    }
  }

  static bool isWfh(dynamic raw) => _key(raw) == 'wfh';

  /// Groups for the filter and the monthly summary. Arriving or leaving early
  /// is still a day at the office, so both count as present.
  static bool matches(dynamic raw, String filter) {
    final key = _key(raw);
    switch (filter) {
      case 'all':
        return true;
      case 'present':
        return const [
          'present',
          'early-checkin',
          'early-departure',
        ].contains(key);
      default:
        return key == _key(filter);
    }
  }

  /// Date and time come as `2026-12-25` and `10:05:00`, already in Indian time.
  static DateTime? parseTime(dynamic date, dynamic time) {
    if (date == null || time == null || '$time'.isEmpty) return null;
    return DateTime.tryParse('${'$date'.split('T').first}T$time');
  }

  static String duration(DateTime? from, DateTime? to) {
    if (from == null || to == null || to.isBefore(from)) return '--';
    final d = to.difference(from);
    return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
  }
}
