import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The signed-in user as saved at login.
class UserSession {
  final Map<String, dynamic> user;

  const UserSession(this.user);

  static Future<UserSession?> load() async {
    final prefs = await SharedPreferences.getInstance();
    return parse(prefs.getString('user'));
  }

  static UserSession? parse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['id'] != null) {
        return UserSession(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  String get id => user['id'].toString();
  String get email => user['email']?.toString() ?? '';

  String get name {
    final full = '${user['firstName'] ?? ''} ${user['lastName'] ?? ''}'.trim();
    return full.isEmpty ? 'User' : titleCase(full);
  }

  String? get companyId {
    final company = user['company'];
    return (user['companyId'] ?? (company is Map ? company['id'] : null))
        ?.toString();
  }

  /// The company's opening hours, from which the length of a work day follows.
  /// Null when the company has not filled them in.
  Duration? get workDay {
    final company = user['company'];
    if (company is! Map) return null;
    return timeBetween(
      company['openingTime'] ?? company['workingHoursStart'],
      company['closingTime'] ?? company['workingHoursEnd'],
    );
  }

  /// How long it is from one clock time to the next, or null when one of them
  /// is missing.
  static Duration? timeBetween(dynamic start, dynamic end) {
    final from = _minutes(start);
    final to = _minutes(end);
    if (from == null || to == null || from == to) return null;
    // A night shift ends on the next day.
    return Duration(minutes: (to - from) % Duration.minutesPerDay);
  }

  /// Reads `09:00` and `09:00 AM` as minutes after midnight.
  static int? _minutes(dynamic time) {
    final match = RegExp(
      r'^\s*(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp][Mm])?\s*$',
    ).firstMatch('$time');
    if (match == null) return null;
    var hour = int.parse(match[1]!);
    final half = match[3]?.toUpperCase();
    if (half != null) hour = hour % 12 + (half == 'PM' ? 12 : 0);
    return hour * 60 + int.parse(match[2]!);
  }

  List<String> get roleNames {
    final roles = user['roles'];
    if (roles is String) return [roles];
    if (roles is! List) return const [];
    return roles
        .map((r) => (r is Map ? r['name'] : r)?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .toList();
  }

  String get roleLabel =>
      roleNames.isEmpty ? 'Employee' : titleCase(roleNames.first);

  bool _hasRole(List<String> names) =>
      roleNames.any((r) => names.contains(r.toLowerCase()));

  /// Admins get their own home with the whole team on it.
  bool get isAdmin => _hasRole(const ['admin', 'super admin']);

  /// The roles the server shows the whole employee list to.
  bool get seesTeam =>
      isAdmin || _hasRole(const ['ceo', 'cfo', 'manager', 'hr']);

  /// Mirrors the server's rule, so the app only offers what will be accepted.
  /// The server still makes the final decision.
  bool can(String action, String resource) {
    if (isAdmin) return true;
    final permissions = user['permissions'];
    if (permissions is! List) return false;
    return permissions.whereType<Map>().any(
      (p) =>
          (p['resource'] == resource || p['resource'] == 'all') &&
          (p['action'] == action || p['action'] == 'manage'),
    );
  }

  static String titleCase(String text) => text
      .split(' ')
      .map(
        (w) =>
            w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase(),
      )
      .join(' ');
}
