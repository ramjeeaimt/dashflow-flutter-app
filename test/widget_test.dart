import 'dart:convert';
import 'dart:io';

import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/core/app_version.dart';
import 'package:dashflow/core/archive/models/document_model.dart';
import 'package:dashflow/features/employees/models/employee_model.dart';
import 'package:dashflow/features/employees/pages/add_employee_sheet.dart';
import 'package:dashflow/features/admin/shared/admin_bottom_bar.dart';
import 'package:dashflow/core/notifications/arrival_alert.dart';
import 'package:dashflow/features/requests/staff_request.dart';
import 'package:dashflow/shared/components/bottom_bar.dart';
import 'package:dashflow/features/payslip/pages/payslip_list_screen.dart';
import 'package:dashflow/features/profile/pages/change_password_dialog.dart';
import 'package:dashflow/features/task/task_details.dart';
import 'package:dashflow/shared/utils/attendance_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object? body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Answers every request with [handler] and records what was asked.
List<http.Request> _serve(http.Response Function(http.Request) handler) {
  final requests = <http.Request>[];
  ApiService.client = MockClient((request) async {
    requests.add(request);
    return handler(request);
  });
  return requests;
}

Matcher _apiError(String message, [int? status]) => throwsA(
  isA<ApiException>()
      .having((e) => e.message, 'message', message)
      .having((e) => e.statusCode, 'statusCode', status),
);

const _user = {
  'id': 'u1',
  'email': 'asha@example.com',
  'firstName': 'asha',
  'lastName': 'RAO',
  'companyId': 'c1',
  'roles': [
    {'name': 'Employee'},
  ],
  'permissions': [
    {'action': 'create', 'resource': 'task'},
  ],
};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'token': 'real-token',
      'user': jsonEncode(_user),
    });
  });

  group('ApiService', () {
    test('a refused check-in fails and leaves nothing on the phone', () async {
      _serve((_) => _json({'statusCode': 400, 'message': 'Too far away'}, 400));
      await expectLater(
        ApiService.checkIn('u1', 1, 2, 'Office', ''),
        _apiError('Too far away', 400),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'token', 'user'});
    });

    test('no network is an error, not a pretend success', () async {
      ApiService.client = MockClient(
        (_) async => throw const SocketException('offline'),
      );
      await expectLater(
        ApiService.updateTask(taskId: 't1', status: 'COMPLETED'),
        throwsA(
          isA<ApiException>().having((e) => e.isOffline, 'offline', true),
        ),
      );
    });

    test('a wrong password does not sign anyone in', () async {
      SharedPreferences.setMockInitialValues({});
      _serve((_) => _json({'message': 'Invalid credentials'}, 401));
      await expectLater(
        ApiService.login('admin@example.com', 'nope'),
        _apiError('Invalid credentials', 401),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), isNull);
    });

    test('login stores the token and user', () async {
      SharedPreferences.setMockInitialValues({});
      _serve(
        (_) => _json({
          'data': {'access_token': 'abc', 'user': _user},
        }),
      );
      await ApiService.login(' asha@example.com ', 'secret');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('token'), 'abc');
      expect((await UserSession.load())!.id, 'u1');
    });

    test('changing the password checks the current one first', () async {
      final requests = _serve((_) => _json({'message': 'no'}, 401));
      await expectLater(
        ApiService.changePassword(
          email: 'asha@example.com',
          currentPassword: 'wrong',
          newPassword: 'new-one',
        ),
        _apiError('Your current password is not correct.', 401),
      );
      expect(requests.map((r) => r.url.path), ['/api/auth/login']);
    });

    test('the current password is sent along with the new one', () async {
      final requests = _serve((_) => _json({'data': {}}));
      await ApiService.changePassword(
        email: 'asha@example.com',
        currentPassword: 'old-one',
        newPassword: 'new-one',
      );
      expect(requests.last.url.path, '/api/auth/change-password');
      expect(jsonDecode(requests.last.body), {
        'currentPassword': 'old-one',
        'newPassword': 'new-one',
      });
    });

    test('too many attempts are explained in plain words', () {
      expect(
        ApiService.errorMessageFrom(
          _json({'message': 'ThrottlerException: Too Many Requests'}, 429),
        ),
        'Too many attempts. Please wait a minute and try again.',
      );
    });

    test('payslips leave out drafts and start with the newest', () async {
      _serve(
        (_) => _json({
          'data': [
            {'month': 11, 'year': 2026, 'status': 'paid'},
            {'month': 1, 'year': 2027, 'status': 'sent'},
            {'month': 12, 'year': 2026, 'status': 'draft'},
          ],
        }),
      );
      final slips = await ApiService.getMyPayslips('u1');
      expect(slips.map((s) => s['month']), [1, 11]);
    });

    test('validation messages from the server are readable', () {
      expect(
        ApiService.errorMessageFrom(
          _json({
            'message': ['a is required', 'b is required'],
          }, 400),
        ),
        'a is required\nb is required',
      );
      expect(
        ApiService.errorMessageFrom(http.Response('<html>', 502)),
        'The server had a problem. Please try again in a moment.',
      );
    });

    test('leftovers of the old pretend mode are removed', () async {
      SharedPreferences.setMockInitialValues({
        'token': 'real-token',
        'local_mock_tasks': '[]',
      });
      await ApiService.removeLegacyLocalData();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'token'});
    });
  });

  group('Models', () {
    test('session reads name, company and permissions', () {
      final session = UserSession.parse(jsonEncode(_user))!;
      expect(session.name, 'Asha Rao');
      expect(session.companyId, 'c1');
      expect(session.can('create', 'task'), isTrue);
      expect(session.can('create', 'employee'), isFalse);
      expect(UserSession.parse('not json'), isNull);
    });

    test('the length of a work day comes from the company', () {
      Duration? day(Object? company) =>
          UserSession({'id': 'u1', 'company': company}).workDay;
      expect(
        day({'openingTime': '09:30', 'closingTime': '18:00'}),
        const Duration(hours: 8, minutes: 30),
      );
      expect(
        day({'workingHoursStart': '09:00 AM', 'workingHoursEnd': '05:00 PM'}),
        const Duration(hours: 8),
      );
      expect(
        day({'openingTime': '22:00', 'closingTime': '06:00'}),
        const Duration(hours: 8),
      );
      expect(day({'openingTime': null, 'closingTime': '18:00'}), isNull);
      expect(day(null), isNull);
    });

    test('employee details come from the nested user', () {
      final e = EmployeeModel.fromJson({
        'id': 'uuid',
        'employeeCode': 'EMP-7',
        'user': {
          'firstName': 'Asha',
          'lastName': 'Rao',
          'email': 'asha@example.com',
          'phone': '123',
        },
        'department': {'id': 'd', 'name': 'Finance'},
        'designation': {'id': 'x', 'name': 'Accountant'},
      });
      expect(e.fullName, 'Asha Rao');
      expect(e.email, 'asha@example.com');
      expect(e.employeeCode, 'EMP-7');
      expect(e.department, 'Finance');
      expect(e.designation, 'Accountant');
    });

    test('next employee code keeps its zeros', () {
      expect(AddEmployeeSheet.nextCode('EMP-009'), 'EMP-010');
      expect(AddEmployeeSheet.nextCode('EMP-999'), 'EMP-1000');
      expect(AddEmployeeSheet.nextCode(null), '');
    });

    test('leave keeps the company type name', () {
      final leave = StaffRequest.leave({
        'id': 'l1',
        'type': 'Earned Leave',
        'status': 'rejected',
        'startDate': '2026-12-01',
        'endDate': '2026-12-02',
      });
      expect(leave.type, 'Earned Leave');
      expect(leave.duration, '2 days');
      expect(leave.status, RequestStatus.declined);
    });

    test('only a task that was just assigned rings like a call', () {
      const push = {'tone': 'task', 'type': 'TASK_ASSIGNED', 'taskId': 't1'};
      bool rings(String title, [Map<String, dynamic> data = push]) =>
          ArrivalAlert.isNewTask(data, title);
      expect(rings('New task assigned'), isTrue);
      // The server sends these with the same type.
      expect(rings('Task update'), isFalse);
      expect(rings('⏰ Task due tomorrow'), isFalse);
      expect(rings('New task assigned', {...push, 'tone': 'general'}), isFalse);
    });

    test('own check-in and check-out messages open nothing', () {
      const push = {'type': 'attendance', 'tone': 'general'};
      bool quiet(String title, [Map<String, String> data = push]) =>
          ArrivalAlert.isOwnAttendance(data, title);
      expect(quiet('Check-Out Successful'), isTrue);
      expect(quiet('Check-In Successful'), isTrue);
      expect(quiet('Late Check-in'), isTrue);
      expect(quiet('Early Check-in'), isTrue);
      expect(quiet('Employee Checked Out'), isFalse);
      expect(quiet('Check-Out Successful', {'type': 'hr'}), isFalse);
    });

    test('admins start on the page of the whole team', () {
      UserSession user(String role) => UserSession({
        'id': 'u1',
        'roles': [
          {'name': role},
        ],
      });
      expect(homeFor(user('Admin')), isA<AdminBottomBarWidget>());
      expect(homeFor(user('Employee')), isA<BottomBarWidget>());
      expect(homeFor(user('Manager')), isA<BottomBarWidget>());
      expect(homeFor(null), isA<BottomBarWidget>());
    });

    test('attendance statuses', () {
      expect(AttendanceStatus.label('early_departure'), 'Left Early');
      expect(AttendanceStatus.matches('early_checkin', 'present'), isTrue);
      expect(AttendanceStatus.matches('late', 'present'), isFalse);
      expect(
        AttendanceStatus.duration(
          AttendanceStatus.parseTime('2026-12-25', '10:05:00'),
          AttendanceStatus.parseTime('2026-12-25', '18:35:00'),
        ),
        '8h 30m',
      );
    });

    test('documents are merged, newest first', () {
      final documents = DocumentModel.listFrom({
        'policies': [
          {'id': 'p', 'title': 'Policy', 'publishedAt': '2026-01-01T00:00:00Z'},
        ],
        'received': [
          {
            'id': 'r',
            'title': 'Letter',
            'sentAt': '2026-02-01T00:00:00Z',
            'requireAcknowledgement': true,
          },
        ],
      });
      expect(documents.map((d) => d.name), ['Letter', 'Policy']);
      expect(documents.first.needsAcknowledgement, isTrue);
    });
  });

  test('the version shown in the app is the one that is built', () {
    final version = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, version);
  });

  group('Screens', () {
    testWidgets('payslips show the server figures', (tester) async {
      _serve(
        (_) => _json({
          'data': [
            {
              'month': 11,
              'year': 2026,
              'status': 'paid',
              'basicSalary': 50000,
              'allowances': 5000,
              'deductions': 2000,
              'pfEmployee': 1800,
              'professionalTax': 200,
              'netSalary': 53000,
            },
          ],
        }),
      );
      await tester.pumpWidget(const MaterialApp(home: PayslipListScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('November 2026'));
      await tester.pumpAndSettle();
      // In the list and in the opened payslip.
      expect(find.text('₹53,000.00'), findsNWidgets(2));
      expect(find.text('₹2,000.00'), findsOneWidget);
      expect(find.text('Loan recovery'), findsNothing);
    });

    testWidgets('payslip failure is shown with a retry', (tester) async {
      _serve((_) => _json({'message': 'Down for repair'}, 503));
      await tester.pumpWidget(const MaterialApp(home: PayslipListScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Down for repair'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('a task only flips when the server saved it', (tester) async {
      var saves = false;
      await tester.pumpWidget(
        MaterialApp(
          home: TaskDetailsPage(
            task: const {'title': 'Write report', 'status': 'todo'},
            onChange: ({status, priority}) async => saves,
          ),
        ),
      );
      await tester.tap(find.text('Mark finished'));
      await tester.pumpAndSettle();
      expect(find.text('Mark finished'), findsOneWidget);

      saves = true;
      await tester.tap(find.text('Mark finished'));
      await tester.pumpAndSettle();
      expect(find.text('Reopen task'), findsOneWidget);
    });

    testWidgets('change password refuses a mismatch', (tester) async {
      final requests = _serve((_) => _json({}));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: ChangePasswordSheet(email: 'a@example.com')),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'old-one');
      await tester.enterText(fields.at(1), 'new-one');
      await tester.enterText(fields.at(2), 'other');
      await tester.tap(find.text('Save password'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(requests, isEmpty);
    });
  });
}
