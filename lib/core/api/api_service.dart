import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dashflow/core/notifications/push_notifications.dart';
import 'package:dashflow/features/auth/pages/login_screen.dart';
import 'package:dashflow/main.dart';

/// A request that did not succeed. [message] is safe to show to the user: it is
/// the server's own message whenever the server sent one.
class ApiException implements Exception {
  final String message;

  /// HTTP status, or null when the server could not be reached.
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  bool get isOffline => statusCode == null;
  bool get isForbidden => statusCode == 403;

  @override
  String toString() => message;
}

/// Every call either returns what the server answered or throws an
/// [ApiException]. Nothing here may pretend that a failed request worked.
class ApiService {
  static const String baseUrl = 'https://api.dashflow.difmo.com/api';

  static const _timeout = Duration(seconds: 30);

  /// Replaced in tests.
  @visibleForTesting
  static http.Client client = http.Client();

  static final Logger _logger = Logger(
    printer: PrettyPrinter(
      methodCount: 0,
      errorMethodCount: 5,
      lineLength: 80,
      colors: true,
      printEmojis: true,
      dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
    ),
  );

  static bool _signingOut = false;

  // ── Request plumbing ─────────────────────────────────────────────────────

  static Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String?>? query,
    Object? body,
    bool auth = true,
    Duration timeout = _timeout,
  }) async {
    final params = <String, String>{
      for (final entry in (query ?? const <String, String?>{}).entries)
        if (entry.value != null) entry.key: entry.value!,
    };
    final uri = Uri.parse(
      '$baseUrl$path',
    ).replace(queryParameters: params.isEmpty ? null : params);

    String? token;
    if (auth) {
      final prefs = await SharedPreferences.getInstance();
      token = prefs.getString('token');
    }
    final headers = {
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
    final payload = body == null ? null : jsonEncode(body);

    http.Response response;
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (payload != null) request.body = payload;
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      _log('$method $path timed out');
      throw const ApiException(
        'The server is taking too long to respond. Please try again.',
      );
    } catch (e) {
      _log('$method $path failed: $e');
      throw const ApiException(
        'Could not reach the server. Please check your internet connection and try again.',
      );
    }

    _log('$method $path → ${response.statusCode}');

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      try {
        return _extractData(jsonDecode(response.body));
      } on FormatException {
        throw ApiException(
          'The server sent an unexpected reply. Please try again.',
          statusCode: response.statusCode,
        );
      }
    }

    if (response.statusCode == 401 && token != null && token.isNotEmpty) {
      await _handleUnauthorized(token);
      throw const ApiException(
        'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }
    throw ApiException(
      errorMessageFrom(response),
      statusCode: response.statusCode,
    );
  }

  /// Method, path and status only. Tokens, passwords and personal data must
  /// never reach the device log.
  static void _log(String line) {
    if (kDebugMode) _logger.i(line);
  }

  @visibleForTesting
  static String errorMessageFrom(http.Response response) {
    if (response.statusCode == 429) {
      return 'Too many attempts. Please wait a minute and try again.';
    }
    try {
      final decoded = jsonDecode(response.body);
      final message = decoded is Map ? decoded['message'] : null;
      if (message is List && message.isNotEmpty) return message.join('\n');
      if (message is String && message.trim().isNotEmpty) return message;
    } catch (_) {}
    if (response.statusCode >= 500) {
      return 'The server had a problem. Please try again in a moment.';
    }
    return 'Something went wrong (error ${response.statusCode}).';
  }

  static dynamic _extractData(dynamic responseData) {
    if (responseData is Map<String, dynamic> &&
        responseData.containsKey('data')) {
      final innerData = responseData['data'];
      if (innerData is Map<String, dynamic> && innerData.containsKey('data')) {
        return innerData['data'];
      }
      return innerData;
    }
    return responseData;
  }

  static List<dynamic> _asList(dynamic data) => data is List ? data : [];

  static Map<String, dynamic> _asMap(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  // ── Session ──────────────────────────────────────────────────────────────

  /// Ends the session after the server rejected [rejectedToken]. Several
  /// requests can fail together, so only the first one signs out.
  static Future<void> _handleUnauthorized(String rejectedToken) async {
    if (_signingOut) return;
    final prefs = await SharedPreferences.getInstance();
    // Someone may have signed in again while this request was in flight.
    if (prefs.getString('token') != rejectedToken) return;
    await signOut();
  }

  /// Clears the session on this device and shows the login screen.
  static Future<void> signOut() async {
    if (_signingOut) return;
    _signingOut = true;
    try {
      await PushNotifications.unregister();
      final prefs = await SharedPreferences.getInstance();
      final intro = introSeen(prefs);
      await prefs.clear();
      if (intro) await markIntroSeen();
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } finally {
      _signingOut = false;
    }
  }

  static const _introKey = 'intro_seen';

  /// Whether the pages about the app were shown on this phone before.
  static bool introSeen(SharedPreferences prefs) =>
      prefs.getBool(_introKey) ?? false;

  static Future<void> markIntroSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_introKey, true);
  }

  /// Older versions kept pretend attendance, tasks, leaves and employees on the
  /// phone, and a pretend login. Removes whatever is left of them.
  static Future<void> removeLegacyLocalData() async {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getString('token') ?? '').startsWith('mock-token')) {
      await prefs.clear();
      return;
    }
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('local_mock_')) await prefs.remove(key);
    }
  }

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final data = _asMap(
      await _send(
        'POST',
        '/auth/login',
        body: {'email': email.trim(), 'password': password},
        auth: false,
      ),
    );
    final token = data['access_token']?.toString() ?? '';
    if (token.isEmpty || data['user'] == null) {
      throw const ApiException('Login failed. Please try again.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
    await prefs.setString('user', jsonEncode(data['user']));
    return data;
  }

  /// Emails a 6-digit code that is valid for five minutes.
  static Future<void> sendPasswordOtp(String email) => _send(
    'POST',
    '/auth/forgot-password/send-otp',
    body: {'email': email.trim()},
    auth: false,
  );

  static Future<void> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) => _send(
    'POST',
    '/auth/forgot-password/reset',
    body: {'email': email.trim(), 'otp': otp, 'newPassword': newPassword},
    auth: false,
  );

  /// The server does not check the current password yet, so it is checked here
  /// first. Otherwise anyone holding an unlocked phone could take the account.
  /// It is sent along as well, for when the server does.
  static Future<void> changePassword({
    required String email,
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _send(
        'POST',
        '/auth/login',
        body: {'email': email.trim(), 'password': currentPassword},
        auth: false,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        throw const ApiException(
          'Your current password is not correct.',
          statusCode: 401,
        );
      }
      rethrow;
    }
    await _send(
      'PATCH',
      '/auth/change-password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  // ── Push token ───────────────────────────────────────────────────────────

  static Future<void> saveFcmToken(
    String token,
    String platform,
    String deviceId,
  ) => _send(
    'POST',
    '/notifications/fcm-token',
    body: {'token': token, 'platform': platform, 'deviceId': deviceId},
  );

  /// Best effort: signing out must work offline and with an expired session,
  /// so a rejected request here must not start another sign-out.
  static Future<void> removeFcmToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final auth = prefs.getString('token');
      if (auth == null || auth.isEmpty) return;
      final request =
          http.Request('DELETE', Uri.parse('$baseUrl/notifications/fcm-token'))
            ..headers.addAll({
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $auth',
            })
            ..body = jsonEncode({'token': token});
      await client.send(request).timeout(const Duration(seconds: 8));
    } catch (e) {
      _log('removeFcmToken failed: $e');
    }
  }

  // ── Attendance ───────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> checkIn(
    String employeeId,
    double latitude,
    double longitude,
    String location,
    String notes,
  ) async => _asMap(
    await _send(
      'POST',
      '/attendance/check-in',
      body: {
        'employeeId': employeeId,
        'latitude': latitude,
        'longitude': longitude,
        'location': location,
        'notes': notes,
      },
    ),
  );

  static Future<Map<String, dynamic>> checkOut(
    String attendanceId,
    double latitude,
    double longitude,
    String notes,
  ) async => _asMap(
    await _send(
      'POST',
      '/attendance/check-out',
      body: {
        'attendanceId': attendanceId,
        'latitude': latitude,
        'longitude': longitude,
        'notes': notes,
      },
    ),
  );

  /// Today's record, or null when there is none yet.
  static Future<Map<String, dynamic>?> getTodayAttendance(
    String employeeId,
  ) async {
    final data = await _send('GET', '/attendance/today/$employeeId');
    return data is Map && data['id'] != null
        ? Map<String, dynamic>.from(data)
        : null;
  }

  static Future<List<dynamic>> getAttendanceHistory(
    String employeeId, {
    String? startDate,
    String? endDate,
  }) async => _asList(
    await _send(
      'GET',
      '/attendance',
      query: {
        'employeeId': employeeId,
        'startDate': startDate,
        'endDate': endDate,
      },
    ),
  );

  /// Everyone's records of one day.
  static Future<List<dynamic>> getTeamAttendance(
    String? companyId,
    String day,
  ) async => _asList(
    await _send(
      'GET',
      '/attendance',
      query: {'companyId': companyId, 'startDate': day, 'endDate': day},
    ),
  );

  // ── Work from home ───────────────────────────────────────────────────────

  /// Asks HR to approve working from home. Checking in away from the office
  /// only works on days that were approved.
  static Future<Map<String, dynamic>> requestWorkFromHome({
    required String employeeId,
    required String startDate,
    required String endDate,
    required String reason,
  }) async => _asMap(
    await _send(
      'POST',
      '/wfh-requests',
      body: {
        'employeeId': employeeId,
        'startDate': startDate,
        'endDate': endDate,
        'reason': reason,
      },
    ),
  );

  static Future<List<dynamic>> getWorkFromHomeRequests(String userId) async =>
      _asList(
        await _send('GET', '/wfh-requests', query: {'employeeId': userId}),
      );

  /// The requests of everyone in the company. The server answers with those of
  /// every company, so the others are left out here.
  static Future<List<dynamic>> getTeamWorkFromHomeRequests(
    String? companyId,
  ) async => _ofCompany(await _send('GET', '/wfh-requests'), companyId);

  static Future<void> decideWorkFromHome(
    String requestId, {
    required bool approve,
    String comment = '',
  }) => _send(
    'PATCH',
    '/wfh-requests/$requestId/status',
    body: _decision(approve, comment),
  );

  /// Takes back one's own request while it is still pending.
  static Future<void> withdrawWorkFromHome(String requestId) =>
      _send('DELETE', '/wfh-requests/$requestId');

  static Map<String, Object> _decision(bool approve, String comment) => {
    'status': approve ? 'APPROVED' : 'REJECTED',
    if (comment.trim().isNotEmpty) 'adminComment': comment.trim(),
  };

  static List<dynamic> _ofCompany(dynamic data, String? companyId) =>
      _asList(data).where((record) {
        final employee = record is Map ? record['employee'] : null;
        final company = employee is Map ? employee['companyId'] : null;
        return companyId == null || company == null || company == companyId;
      }).toList();

  // ── Employees ────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getEmployees({String? userId}) async =>
      _asList(await _send('GET', '/employees', query: {'userId': userId}));

  /// The signed-in user's own employee record, or null when they have none.
  static Future<Map<String, dynamic>?> getMyEmployee(String userId) async {
    final list = await getEmployees(userId: userId);
    if (list.isEmpty || list.first is! Map) return null;
    return Map<String, dynamic>.from(list.first as Map);
  }

  static Future<void> deleteEmployee(String employeeId) =>
      _send('DELETE', '/employees/$employeeId');

  /// Changes only the given fields. The server ignores `email` and `phone`
  /// here. With `roleIds` it replaces all roles and tells the person.
  static Future<void> updateEmployee(
    String employeeId,
    Map<String, Object> changes,
  ) => _send('PUT', '/employees/$employeeId', body: changes);

  /// The roles of the company, as `{id, name}`.
  static Future<List<dynamic>> getRoles() async =>
      _asList(await _send('GET', '/access-control/roles'));

  static Future<List<dynamic>> getDepartments() async =>
      _asList(await _send('GET', '/departments'));

  static Future<List<dynamic>> getDesignations() async =>
      _asList(await _send('GET', '/designations'));

  static Future<String?> getLastEmployeeCode() async => _asMap(
    await _send('GET', '/employees/last-code'),
  )['lastCode']?.toString();

  static Future<Map<String, dynamic>> createEmployee({
    required String employeeCode,
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    required String hireDate,
    String role = 'Employee',
    String? departmentId,
    String? designationId,
  }) async => _asMap(
    await _send(
      'POST',
      '/employees',
      body: {
        'employeeCode': employeeCode,
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'phone': phone,
        'password': password,
        'role': role,
        'hireDate': hireDate,
        'departmentId': ?departmentId,
        'designationId': ?designationId,
      },
    ),
  );

  // ── Leave ────────────────────────────────────────────────────────────────

  static Future<List<dynamic>> getLeaveHistory(String employeeId) async =>
      _asList(await _send('GET', '/leaves', query: {'employeeId': employeeId}));

  /// The requests of everyone in the company.
  static Future<List<dynamic>> getTeamLeaves() async =>
      _asList(await _send('GET', '/leaves'));

  /// HR's final word on a leave request. The server then updates the balance
  /// and the attendance, and tells the person.
  static Future<void> decideLeave(
    String leaveId, {
    required bool approve,
    String comment = '',
  }) => _send(
    'PATCH',
    '/leaves/$leaveId/status',
    body: _decision(approve, comment),
  );

  /// The company's leave types with the days the user has left of each.
  static Future<List<dynamic>> getMyLeaveBalances() async =>
      _asList(await _send('GET', '/hr/leave/balances/me'));

  static Future<Map<String, dynamic>> applyLeave({
    required String employeeId,
    required String leaveType,
    required String startDate,
    required String endDate,
    required String reason,
    String? leaveTypeId,
    bool halfDay = false,
  }) async => _asMap(
    await _send(
      'POST',
      '/leaves',
      body: {
        'employeeId': employeeId,
        'type': leaveType,
        'leaveTypeId': ?leaveTypeId,
        'startDate': startDate,
        'endDate': endDate,
        'reason': reason,
        'halfDay': halfDay,
      },
    ),
  );

  /// Takes back one's own request while it is still pending.
  static Future<void> withdrawLeave(String leaveId) =>
      _send('DELETE', '/leaves/$leaveId');

  // ── Payslips ─────────────────────────────────────────────────────────────

  /// Payslips that were sent or paid, newest first. Drafts are left out: the
  /// server includes them when the caller is an admin.
  static Future<List<Map<String, dynamic>>> getMyPayslips(String userId) async {
    final data = await _send(
      'GET',
      '/finance/payroll',
      query: {'employeeId': userId},
    );
    int period(Map<String, dynamic> p) =>
        (int.tryParse('${p['year']}') ?? 0) * 100 +
        (int.tryParse('${p['month']}') ?? 0);
    return _asList(data)
        .whereType<Map>()
        .map((p) => Map<String, dynamic>.from(p))
        .where(
          (p) =>
              const ['sent', 'paid'].contains('${p['status']}'.toLowerCase()),
        )
        .toList()
      ..sort((a, b) => period(b).compareTo(period(a)));
  }

  // ── Tasks ────────────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> createTask({
    required String title,
    required String description,
    required String companyId,
    String? status,
    String? priority,
    String? dueDate,
    String? projectId,
    String? assigneeId,
  }) async {
    try {
      return _asMap(
        await _send(
          'POST',
          '/projects/tasks',
          body: {
            'title': title,
            'description': description,
            'companyId': companyId,
            'status': ?status,
            'priority': ?priority,
            'dueDate': ?dueDate,
            'projectId': ?projectId,
            'assigneeId': ?assigneeId,
          },
        ),
      );
    } on ApiException catch (e) {
      if (!e.isForbidden) rethrow;
      throw const ApiException(
        'You do not have permission to create tasks. Please ask your admin.',
        statusCode: 403,
      );
    }
  }

  static Future<List<dynamic>> getProjects(String companyId) async =>
      _asList(await _send('GET', '/projects', query: {'companyId': companyId}));

  /// Every task the signed-in user may see.
  static Future<List<dynamic>> fetchTasksByCompany(String companyId) async =>
      _asList(
        await _send(
          'GET',
          '/projects/tasks/company',
          query: {'companyId': companyId},
        ),
      );

  static Future<Map<String, dynamic>> updateTask({
    required String taskId,
    String? status,
    String? priority,
  }) async => _asMap(
    await _send(
      'PUT',
      '/projects/tasks/$taskId',
      body: {'status': ?status, 'priority': ?priority},
    ),
  );

  /// Due, unfinished tasks that should be ringing for the signed-in user.
  /// Null when nobody is signed in or the server cannot answer — the caller
  /// should then keep the alarm as it is.
  static Future<Map<String, dynamic>?> fetchTaskAlarm() async {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getString('token') ?? '').isEmpty) return null;
    try {
      final data = await _send(
        'GET',
        '/projects/tasks/alarm',
        timeout: const Duration(seconds: 8),
      );
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } on ApiException catch (e) {
      _log('Task alarm status unavailable: $e');
      return null;
    }
  }

  // ── Notifications, announcements, documents ──────────────────────────────

  /// The current user's notifications, newest first.
  static Future<List<dynamic>> getMyNotifications() async =>
      _asList(await _send('GET', '/notifications/mine'));

  static Future<void> markAllNotificationsRead() =>
      _send('POST', '/notifications/mark-read');

  static Future<void> clearNotifications() =>
      _send('DELETE', '/notifications/clear');

  /// Company announcements, pinned ones first.
  static Future<List<dynamic>> getAnnouncements() async =>
      _asList(await _send('GET', '/hr/announcements'));

  /// `{policies: [...], received: [...]}` for the signed-in user.
  static Future<Map<String, dynamic>> getMyDocuments() async =>
      _asMap(await _send('GET', '/documents/me'));
}
