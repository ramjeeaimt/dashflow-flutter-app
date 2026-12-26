import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum RequestStatus {
  pending('Pending', AppColors.warning),
  approved('Approved', AppColors.success),
  declined('Declined', AppColors.error);

  final String label;
  final Color color;
  const RequestStatus(this.label, this.color);

  static RequestStatus from(dynamic raw) => switch ('$raw'.toLowerCase()) {
    'approved' => approved,
    'declined' || 'rejected' => declined,
    _ => pending,
  };
}

/// Something a person asked HR for: leave, or working from home.
class StaffRequest {
  final String id;
  final bool isLeave;

  /// The leave type as the company named it, or "Work from home".
  final String type;

  /// Who asked.
  final String person;
  final DateTime start;
  final DateTime end;
  final bool halfDay;
  final RequestStatus status;
  final String reason;

  /// What HR wrote when deciding, if anything.
  final String comment;

  /// What the reporting manager said, or empty when they are not asked.
  final String managerStatus;

  const StaffRequest({
    required this.id,
    required this.isLeave,
    required this.type,
    required this.person,
    required this.start,
    required this.end,
    required this.halfDay,
    required this.status,
    required this.reason,
    required this.comment,
    required this.managerStatus,
  });

  factory StaffRequest.leave(Map<String, dynamic> json) =>
      StaffRequest._from(json, isLeave: true);

  factory StaffRequest.workFromHome(Map<String, dynamic> json) =>
      StaffRequest._from(json, isLeave: false);

  factory StaffRequest._from(
    Map<String, dynamic> json, {
    required bool isLeave,
  }) {
    String text(String key) => (json[key] ?? '').toString().trim();
    final type = text('type');
    final start = DateTime.tryParse(text('startDate')) ?? DateTime.now();
    return StaffRequest(
      id: text('id'),
      isLeave: isLeave,
      type: !isLeave
          ? 'Work from home'
          : type.isEmpty
          ? 'Leave'
          : UserSession.titleCase(type),
      person: personName(json['employee']),
      start: start,
      end: DateTime.tryParse(text('endDate')) ?? start,
      halfDay: json['halfDay'] == true,
      status: RequestStatus.from(json['status']),
      reason: text('reason'),
      comment: text('adminComment'),
      managerStatus: text('managerStatus'),
    );
  }

  static List<StaffRequest> parse(List<dynamic> data, {required bool leave}) =>
      data
          .whereType<Map>()
          .map(
            (item) => StaffRequest._from(
              Map<String, dynamic>.from(item),
              isLeave: leave,
            ),
          )
          .toList();

  /// The server keeps a person's name under `employee.user`.
  static String personName(dynamic employee) {
    final user = employee is Map ? employee['user'] : null;
    if (user is! Map) return 'Employee';
    final name = '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'.trim();
    return name.isEmpty ? 'Employee' : name;
  }

  String get dates {
    final format = DateFormat('E, d MMM');
    return DateUtils.isSameDay(start, end)
        ? format.format(start)
        : '${format.format(start)} – ${format.format(end)}';
  }

  /// [dates] for next to a name, such as "30 – 31 Dec".
  String get shortDates {
    final last = DateFormat('d MMM').format(end);
    if (DateUtils.isSameDay(start, end)) return last;
    final sameMonth = start.year == end.year && start.month == end.month;
    return '${DateFormat(sameMonth ? 'd' : 'd MMM').format(start)} – $last';
  }

  String get duration {
    if (halfDay) return 'Half day';
    // In UTC, where every day has 24 hours.
    final days =
        DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
    return days > 1 ? '$days days' : 'Full day';
  }

  IconData get icon {
    if (!isLeave) return Icons.home_work_outlined;
    final key = type.toLowerCase();
    if (key.contains('sick')) return Icons.medical_services_outlined;
    if (key.contains('casual')) return Icons.beach_access_outlined;
    return Icons.event_outlined;
  }
}
