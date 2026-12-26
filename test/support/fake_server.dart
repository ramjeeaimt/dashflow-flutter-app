import 'dart:convert';

import 'package:dashflow/core/api/api_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _day(int ago) => DateTime.now()
    .subtract(Duration(days: ago))
    .toIso8601String()
    .split('T')
    .first;

final today = _day(0);

Map<String, Object?> _employee(int n, String first, String last, String dept) =>
    {
      'id': 'e$n',
      'employeeCode': 'EMP-00$n',
      // Number 7 is the person who is signed in.
      'userId': n == 7 ? 'u1' : 'u$n',
      'hireDate': '2025-04-0$n',
      'user': {
        'roles': [
          {'id': 'r1', 'name': 'Employee'},
          if (n == 7) {'id': 'r2', 'name': 'Admin'},
          if (n == 3) {'id': 'r3', 'name': 'HR'},
          if (n == 6) {'id': 'r0', 'name': 'Super Admin'},
        ],
        'permissions': [
          if (n == 2) {'action': 'create', 'resource': 'task'},
        ],
        'firstName': first,
        'lastName': last,
        'email': '${first.toLowerCase()}@example.com',
        'phone': '98765 4321$n',
      },
      'department': {'id': 'd$n', 'name': dept},
      'designation': {'id': 'x1', 'name': 'Executive'},
    };

Map<String, Object?> _by(int i) {
  final (first, last) = const [
    ('Ravi', 'Das'),
    ('Meera', 'Nair'),
    ('Kabir', 'Singh'),
    ('Zoya', 'Khan'),
  ][i % 4];
  return {
    'id': 'e${i % 4 + 2}',
    'companyId': 'c1',
    'user': {'firstName': first, 'lastName': last},
  };
}

/// What the pretend server answers, by path.
final answers = <String, Object?>{
  '/employees': [
    _employee(7, 'Asha', 'Rao', 'Finance'),
    _employee(2, 'Ravi', 'Das', 'Engineering'),
    _employee(3, 'Meera', 'Nair', 'Human Resources'),
    _employee(4, 'Kabir', 'Singh', 'Sales'),
    _employee(5, 'Zoya', 'Khan', 'Engineering'),
    _employee(6, 'Dev', 'Patel', 'Operations'),
  ],
  '/employees/last-code': {'lastCode': 'EMP-007'},
  '/access-control/roles': [
    for (final (i, name) in const [
      'Employee',
      'Admin',
      'HR',
      'Manager',
    ].indexed)
      {'id': 'r${i + 1}', 'name': name},
  ],
  '/departments': [
    {'id': 'd1', 'name': 'Finance'},
    {'id': 'd2', 'name': 'Engineering'},
  ],
  '/designations': [
    {'id': 'x1', 'name': 'Accountant'},
  ],
  '/projects/tasks/company': [
    for (final (i, (title, status, priority)) in const [
      ('Write report', 'todo', 'high'),
      ('Call the vendor about the late delivery', 'in-progress', 'medium'),
      ('Update price list', 'todo', 'low'),
      ('Book meeting room', 'done', 'medium'),
      ('Send invoices', 'done', 'urgent'),
    ].indexed)
      {
        'id': 't$i',
        'canEdit': true,
        if (i < 2) 'projectName': 'Office move',
        'title': title,
        'description': i == 2 ? '' : 'For the quarterly review',
        'status': status,
        'priority': priority,
        'isMine': true,
        'assigneeName': 'Asha Rao',
        'deadline': '${_day(-i)}T12:30:00.000Z',
      },
  ],
  '/leaves': [
    for (final (i, (type, status)) in const [
      ('Earned Leave', 'pending'),
      ('Casual Leave', 'approved'),
      ('Sick Leave', 'rejected'),
      ('Casual Leave', 'approved'),
    ].indexed)
      {
        'id': 'l$i',
        'employee': _by(i),
        'type': type,
        'status': status,
        'reason': 'Family function at home',
        'startDate': _day(20 * i - 5),
        'endDate': _day(20 * i - 6),
      },
  ],
  '/hr/leave/balances/me': [
    for (final (code, name, available) in const [
      ('EL', 'Earned Leave', 6),
      ('CL', 'Casual Leave', 4),
      ('SL', 'Sick Leave', 7),
    ])
      {
        'leaveTypeId': 'lt$code',
        'code': code,
        'name': name,
        'available': available,
      },
  ],
  '/attendance': [
    for (final (i, status) in const [
      'late',
      'present',
      'wfh',
      'early_departure',
      'present',
      'absent',
      'half-day',
      'present',
    ].indexed)
      {
        'id': 'a$i',
        'date': _day(i),
        if (status != 'absent') 'checkInTime': '10:0$i:00',
        if (status != 'absent' && i > 0) 'checkOutTime': '18:35:00',
        'status': status,
      },
  ],
  // Everyone on one day.
  '/attendance of the team': [
    for (final (i, status) in const ['present', 'late', 'wfh'].indexed)
      {
        'id': 'ta$i',
        'date': today,
        'employeeId': 'e${i + 2}',
        'employee': _by(i),
        'checkInTime': '09:4$i:00',
        if (i > 0) 'checkOutTime': '18:35:00',
        'status': status,
        'location': 'Office',
      },
  ],
  '/projects': [
    {'id': 'pr1', 'projectName': 'Office move'},
  ],
  '/attendance/today/u1': {
    'id': 'a0',
    'date': today,
    'checkInTime': '10:00:00',
    'status': 'late',
  },
  '/hr/announcements': [
    {'id': 'n1', 'title': 'Office closed on Friday', 'body': 'Enjoy the break'},
  ],
  '/notifications/mine': [
    for (final (i, title) in const [
      'Leave approved',
      'New task assigned',
      'Payslip is ready',
    ].indexed)
      {
        'id': 'n$i',
        'title': title,
        'message': 'Tap to see the details of this update',
        'read': i > 0,
        'isRead': i > 0,
        'createdAt': DateTime.now()
            .subtract(Duration(hours: 3 + i * 26))
            .toUtc()
            .toIso8601String(),
      },
  ],
  '/finance/payroll': [
    for (final month in const [11, 10, 9, 8])
      {
        'month': month,
        'year': 2026,
        'status': month == 11 ? 'sent' : 'paid',
        'basicSalary': 50000,
        'allowances': 5000,
        'deductions': 2000,
        'pfEmployee': 1800,
        'professionalTax': 200,
        'netSalary': 53000,
      },
  ],
  '/wfh-requests': [
    for (final (i, status) in const ['PENDING', 'APPROVED', 'REJECTED'].indexed)
      {
        'id': 'w$i',
        'status': status,
        'reason': 'Plumber is coming',
        'startDate': _day(10 * i - 3),
        'endDate': _day(10 * i - 3 - i),
        'employee': _by(i + 1),
      },
    {
      'id': 'w9',
      'status': 'PENDING',
      'reason': 'Other firm',
      'startDate': today,
      'endDate': today,
      'employee': {
        'id': 'e99',
        'companyId': 'c2',
        'user': {'firstName': 'Stranger', 'lastName': 'Elsewhere'},
      },
    },
  ],
  '/documents/me': {
    'policies': [
      {
        'id': 'p1',
        'title': 'Travel policy',
        'description': 'What you can claim on work trips',
        'publishedAt': '2026-01-01T00:00:00Z',
      },
    ],
    'received': [
      {
        'id': 'r1',
        'title': 'Appointment letter',
        'sentAt': '2026-02-01T00:00:00Z',
        'requireAcknowledgement': true,
      },
    ],
  },
};

/// Answers from [answers]; anything else is a 404. Requests that change
/// something are passed to [onChange] and succeed.
void serveAnswers({void Function(String call, dynamic body)? onChange}) =>
    ApiService.client = MockClient((request) async {
      var path = request.url.path.replaceFirst('/api', '');
      if (request.method != 'GET') {
        onChange?.call(
          '${request.method} $path',
          request.body.isEmpty ? null : jsonDecode(request.body),
        );
        return http.Response('{"data":{}}', 200);
      }
      if (path == '/attendance' &&
          request.url.queryParameters['companyId'] != null) {
        path = '/attendance of the team';
      }
      return http.Response(
        jsonEncode({'data': answers[path]}),
        answers.containsKey(path) ? 200 : 404,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

void serveFailures() => ApiService.client = MockClient(
  (_) async => http.Response('{"message":"Down for repair"}', 503),
);

void signInAsAdmin() => signInAs('Admin');

void signInAs(String role) {
  Logger.level = Level.off;
  SharedPreferences.setMockInitialValues({
    'token': 'real-token',
    'user': jsonEncode({
      'id': 'u1',
      'email': 'asha@example.com',
      'firstName': 'Asha',
      'lastName': 'Rao',
      'companyId': 'c1',
      'company': {'id': 'c1', 'openingTime': '09:30', 'closingTime': '18:30'},
      'roles': [
        {'name': role},
      ],
    }),
  });
}

/// Loads the fonts the app ships. The default test font is far wider than any
/// real one, so layouts would overflow that fit on a phone.
Future<void> loadAppFonts() async {
  WidgetsFlutterBinding.ensureInitialized();
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}
