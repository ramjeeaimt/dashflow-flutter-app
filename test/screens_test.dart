import 'dart:async';
import 'dart:convert';

import 'package:dashflow/company/pages/notifications_page.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/archive/screens/archive_screen.dart';
import 'package:dashflow/core/setup/onboarding_screen.dart';
import 'package:dashflow/core/theme/app_theme.dart';
import 'package:dashflow/features/activities/pages/activity.dart';
import 'package:dashflow/features/activities/pages/attendance_history_page.dart';
import 'package:dashflow/features/admin/attendance/admin_attendance_screen.dart';
import 'package:dashflow/features/admin/leaves/admin_leaves_screen.dart';
import 'package:dashflow/features/admin/settings/admin_access_control_screen.dart';
import 'package:dashflow/features/admin/shared/admin_bottom_bar.dart';
import 'package:dashflow/features/auth/pages/account_activate_screen.dart';
import 'package:dashflow/features/auth/pages/forgot_password_screen.dart';
import 'package:dashflow/features/auth/pages/login_screen.dart';
import 'package:dashflow/features/auth/pages/reset_password_screen.dart';
import 'package:dashflow/features/auth/pages/verify_email_screen.dart';
import 'package:dashflow/features/employees/pages/employees_list_screen.dart';
import 'package:dashflow/features/leaves/pages/leaves_screen.dart';
import 'package:dashflow/features/leaves/pages/new_leave_screen.dart';
import 'package:dashflow/features/payslip/pages/payslip_list_screen.dart';
import 'package:dashflow/features/profile/pages/profile.dart';
import 'package:dashflow/features/task/new_task_alert_screen.dart';
import 'package:dashflow/features/task/task_page.dart';
import 'package:dashflow/features/wfh/pages/new_wfh_screen.dart';
import 'package:dashflow/features/wfh/pages/wfh_screen.dart';
import 'package:dashflow/shared/components/bottom_bar.dart';
import 'package:dashflow/shared/ui/app_bottom_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fake_server.dart';

/// Every main screen, with a text that proves its data arrived. A layout
/// overflow or an uncaught error fails the test.
final _screens = <String, (Widget, String?)>{
  'home': (const BottomBarWidget(), 'Write report'),
  'activity': (const ActivityPage(), 'Late'),
  'attendance': (
    const AttendanceHistoryPage(employeeId: 'u1', userName: 'Asha Rao'),
    'Late',
  ),
  'leave': (const LeaveScreen(), 'Earned Leave'),
  'new leave': (const NewLeaveScreen(), 'Earned Leave'),
  'tasks': (const TaskPage(), 'Write report'),
  'team': (const EmployeesListScreen(), 'Asha Rao'),
  'payslips': (const PayslipListScreen(), 'November 2026'),
  'profile': (const ProfilePage(), 'EMP-007'),
  'documents': (const ArchiveScreen(), 'Travel policy'),
  'notifications': (const NotificationsPage(), 'Leave approved'),
  'work from home': (const WfhScreen(), 'Declined'),
  'ask to work from home': (const NewWfhScreen(), null),
  'admin home': (const AdminBottomBarWidget(), 'Ravi Das'),
  'admin requests': (const AdminLeavesScreen(), 'Zoya Khan'),
  'admin attendance': (const AdminAttendanceScreen(), 'Kabir Singh'),
  'admin access': (const AdminAccessControlScreen(), 'extra permission'),
  'new task alert': (
    NewTaskAlertScreen(
      title: 'New task assigned',
      body: 'You were assigned "Write report".',
      onOpen: () {},
    ),
    'Write report',
  ),
  'login': (const LoginScreen(), null),
  'forgot password': (const ForgotPasswordScreen(), null),
  'enter code': (const VerifyEmailScreen(email: 'asha@example.com'), null),
  'new password': (
    const ResetPasswordScreen(email: 'asha@example.com', otp: '123456'),
    null,
  ),
  'activate account': (const ActivateAccountPage(), null),
  'intro': (const OnboardingScreen(), null),
};

Future<void> _open(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: AppTheme.light, home: screen),
    ),
  );
  // Not pumpAndSettle: spinners never settle.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A tab of the bottom bar.
Finder _tab(String name) => find.descendant(
  of: find.byType(AppBottomBar),
  matching: find.bySemanticsLabel(name),
);

void main() {
  setUpAll(loadAppFonts);
  setUp(signInAsAdmin);

  for (final MapEntry(key: name, value: (screen, text)) in _screens.entries) {
    testWidgets('$name opens with data', (tester) async {
      serveAnswers();
      await _open(tester, screen);
      if (text != null) expect(find.textContaining(text), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$name fits a small phone with large text', (tester) async {
      serveAnswers();
      await _open(tester, screen, size: const Size(320, 600), textScale: 1.3);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$name opens while the server is failing', (tester) async {
      serveFailures();
      await _open(tester, screen);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the bottom bar opens every tab and hides nothing', (
    tester,
  ) async {
    serveAnswers();
    await _open(
      tester,
      const BottomBarWidget(),
      size: const Size(320, 600),
      textScale: 1.3,
    );
    Future<void> open(String tab) async {
      await tester.tap(_tab(tab));
      await tester.pumpAndSettle();
    }

    await open('Activity');
    expect(find.text('Pick date').hitTestable(), findsOneWidget);
    await open('Profile');
    // The last line of the page must scroll clear of the bar.
    await tester.drag(
      find.text('Payslips').hitTestable(),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Dashflow 1').hitTestable(), findsOneWidget);
    await open('Home');
    expect(find.text('Check out').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home shows the check-out button without scrolling', (
    tester,
  ) async {
    serveAnswers();
    await _open(tester, const BottomBarWidget(), size: const Size(320, 640));
    expect(find.text('Check out').hitTestable(), findsOneWidget);
    // The office hours of the company, not a fixed number.
    expect(find.text('of 9h'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("home counts towards the person's own shift", (tester) async {
    ApiService.client = MockClient((request) async {
      final path = request.url.path.replaceFirst('/api', '');
      final answer = path == '/attendance'
          ? [
              {
                'id': 'a0',
                'date': today,
                'status': 'present',
                'employee': {'startTime': '10:00', 'endTime': '18:00'},
              },
            ]
          : answers[path];
      return http.Response(jsonEncode({'data': answer}), 200);
    });
    await _open(tester, const BottomBarWidget());
    // The company is open for nine hours.
    expect(find.text('of 8h'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home keeps its button and status during a refresh', (
    tester,
  ) async {
    serveAnswers();
    await _open(tester, const BottomBarWidget());
    // From here on the server does not answer.
    final never = Completer<http.Response>();
    ApiService.client = MockClient((_) => never.future);
    await tester.drag(find.text('This week'), const Offset(0, 400));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    expect(find.text('Check out'), findsOneWidget);
    expect(find.text('Working'), findsOneWidget);
    expect(find.text('Loading...'), findsNothing);
    never.complete(http.Response('{}', 500));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("home shows no day length while the shift is unknown", (
    tester,
  ) async {
    ApiService.client = MockClient((request) async {
      final path = request.url.path.replaceFirst("/api", "");
      if (path == "/attendance") return http.Response("{}", 500);
      return http.Response(jsonEncode({"data": answers[path]}), 200);
    });
    await _open(tester, const BottomBarWidget());
    expect(find.text("worked"), findsOneWidget);
    expect(find.text("of 9h"), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final name in ['profile', 'new leave', 'login']) {
    testWidgets('$name needs no scrolling on a normal phone', (tester) async {
      serveAnswers();
      await _open(tester, _screens[name]!.$1);
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      expect(position.maxScrollExtent, 0);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a new employee is sent the way the server expects', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    ApiService.client = MockClient((request) async {
      final path = request.url.path.replaceFirst('/api', '');
      if (request.method == 'POST') sent = jsonDecode(request.body);
      return http.Response(jsonEncode({'data': answers[path]}), 200);
    });
    await _open(tester, const EmployeesListScreen());
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    const values = {
      'First name': 'Ravi',
      'Last name': 'Das',
      'Email': 'ravi@example.com',
      'Phone': '999',
      'First password': 'pw1234',
    };
    for (final MapEntry(key: label, :value) in values.entries) {
      await tester.enterText(find.widgetWithText(TextFormField, label), value);
    }
    await tester.ensureVisible(find.text('Add employee').last);
    await tester.tap(find.text('Add employee').last);
    await tester.pumpAndSettle();
    expect(sent, {
      // One more than the last code on the server.
      'employeeCode': 'EMP-008',
      'firstName': 'Ravi',
      'lastName': 'Das',
      'email': 'ravi@example.com',
      'phone': '999',
      'password': 'pw1234',
      'role': 'Employee',
      'hireDate': today,
    });
    expect(find.text('Employee added.'), findsOneWidget);
  });

  testWidgets('the admin bar opens every tab', (tester) async {
    serveAnswers();
    await _open(
      tester,
      const AdminBottomBarWidget(),
      size: const Size(320, 600),
      textScale: 1.3,
    );
    for (final (tab, text) in const [
      ('Team', 'EMP-007'),
      ('Requests', 'Leave'),
      ('Attendance', 'Today'),
      ('Profile', 'Payslips'),
      ('Home', 'Waiting for approval'),
    ]) {
      await tester.tap(_tab(tab));
      await tester.pumpAndSettle();
      expect(find.textContaining(text), findsWidgets, reason: tab);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an admin approves leave with a comment', (tester) async {
    final calls = <String, dynamic>{};
    serveAnswers(onChange: (call, body) => calls[call] = body);
    await _open(tester, const AdminLeavesScreen());
    await tester.tap(find.text('Ravi Das'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Enjoy');
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(calls, {
      'PATCH /leaves/l0/status': {
        'status': 'APPROVED',
        'adminComment': 'Enjoy',
      },
    });
    expect(find.text('Request approved.'), findsOneWidget);
  });

  testWidgets('an admin declines working from home, after a question', (
    tester,
  ) async {
    final calls = <String, dynamic>{};
    serveAnswers(onChange: (call, body) => calls[call] = body);
    await _open(tester, const AdminLeavesScreen());
    await tester.tap(find.text('Work from home'));
    await tester.pumpAndSettle();
    // The server sends every company's requests.
    expect(find.text('Stranger Elsewhere'), findsNothing);
    await tester.tap(find.text('Meera Nair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Decline').last);
    await tester.pumpAndSettle();
    expect(calls, {
      'PATCH /wfh-requests/w0/status': {'status': 'REJECTED'},
    });
  });

  testWidgets('a request list can show one status', (tester) async {
    serveAnswers();
    await _open(tester, const LeaveScreen());
    await tester.tap(find.text('Declined').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sick Leave'), findsOneWidget);
    expect(find.textContaining('Earned Leave'), findsNothing);
  });

  testWidgets('attendance shows who did not come in', (tester) async {
    serveAnswers();
    await _open(tester, const AdminAttendanceScreen());
    await tester.tap(find.text('Not in'));
    await tester.pumpAndSettle();
    expect(find.text('Zoya Khan'), findsOneWidget);
    expect(find.text('Ravi Das'), findsNothing);
  });

  testWidgets('the team can be filtered, shown again and removed from', (
    tester,
  ) async {
    final calls = <String>[];
    serveAnswers(onChange: (call, _) => calls.add(call));
    await _open(tester, const EmployeesListScreen());
    Future<void> filter(String name) async {
      await tester.tap(find.byTooltip('Filter by department'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    await filter('Sales');
    expect(find.text('Kabir Singh'), findsOneWidget);
    expect(find.text('Ravi Das'), findsNothing);
    await filter('All departments');
    await tester.tap(find.text('Ravi Das'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from team'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(calls, ['DELETE /employees/e2']);
  });

  testWidgets('editing a person sends only what changed', (tester) async {
    final calls = <String, dynamic>{};
    serveAnswers(onChange: (call, body) => calls[call] = body);
    await _open(tester, const EmployeesListScreen());
    await tester.tap(find.text('Ravi Das'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Last name'),
      'Dass',
    );
    await tester.tap(find.text('Engineering').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finance').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(calls, {
      'PUT /employees/e2': {'lastName': 'Dass', 'departmentId': 'd1'},
    });
    expect(find.text('Details saved.'), findsOneWidget);
  });

  testWidgets('an admin changes a role, after a question', (tester) async {
    final calls = <String, dynamic>{};
    serveAnswers(onChange: (call, body) => calls[call] = body);
    await _open(tester, const AdminAccessControlScreen());
    await tester.tap(find.text('Meera Nair'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change role'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('HR').last);
    await tester.tap(find.text('Manager').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save role'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(calls, {
      'PUT /employees/e3': {
        'roleIds': ['r4'],
        'role': 'Manager',
      },
    });
    expect(find.text('Role changed.'), findsOneWidget);
  });

  testWidgets('own and super admin roles cannot be changed', (tester) async {
    serveAnswers();
    await _open(tester, const AdminAccessControlScreen());
    for (final name in ['Asha Rao', 'Dev Patel']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(find.text('Extra permissions'), findsOneWidget);
      expect(find.text('Change role'), findsNothing);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('only those who lead see the tasks of others', (tester) async {
    Future<void> openAs(String role) async {
      signInAs(role);
      ApiService.client = MockClient((request) async {
        final path = request.url.path.replaceFirst('/api', '');
        final answer = path == '/projects/tasks/company'
            ? [
                {
                  'id': 'a',
                  'title': 'My own',
                  'status': 'todo',
                  'isMine': true,
                },
                {
                  'id': 'b',
                  'title': 'Of a colleague',
                  'status': 'todo',
                  'isMine': false,
                  'assigneeName': 'Ravi Das',
                },
              ]
            : answers[path];
        return http.Response(jsonEncode({'data': answer}), 200);
      });
      await _open(tester, TaskPage(key: ValueKey(role)));
      expect(find.text('My own'), findsOneWidget);
    }

    await openAs('Employee');
    expect(find.text('Of a colleague'), findsNothing);
    expect(find.text('1 task left'), findsOneWidget);
    await openAs('Manager');
    expect(find.text('Of a colleague'), findsOneWidget);
  });

  testWidgets('a new task can go to someone else and into a project', (
    tester,
  ) async {
    dynamic sent;
    serveAnswers(onChange: (_, body) => sent = body);
    await _open(tester, const TaskPage());
    await tester.tap(find.text('New task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Pack boxes');
    Future<void> pick(String field, String option) async {
      await tester.ensureVisible(find.text(field));
      await tester.tap(find.text(field));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option).last);
      await tester.pumpAndSettle();
    }

    await pick('Me', 'Ravi Das');
    await pick('None', 'Office move');
    await tester.ensureVisible(find.text('Create task'));
    await tester.tap(find.text('Create task'));
    await tester.pumpAndSettle();
    expect(sent['title'], 'Pack boxes');
    expect(sent['assigneeId'], 'e2');
    expect(sent['projectId'], 'pr1');
  });

  testWidgets('clearing notifications asks first', (tester) async {
    final calls = <String>[];
    serveAnswers(onChange: (call, _) => calls.add(call));
    await _open(tester, const NotificationsPage());
    await tester.tap(find.byTooltip('Clear all'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(calls, ['DELETE /notifications/clear']);
  });

  testWidgets('leave is not sent without a date', (tester) async {
    var posts = 0;
    ApiService.client = MockClient((request) async {
      if (request.method == 'POST') posts++;
      final path = request.url.path.replaceFirst('/api', '');
      return http.Response(jsonEncode({'data': answers[path]}), 200);
    });
    await _open(tester, const NewLeaveScreen());
    await tester.tap(find.text('Send request'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please choose a date.'), findsOneWidget);
    expect(posts, 0);
  });
}
