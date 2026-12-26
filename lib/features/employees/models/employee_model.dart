import 'package:dashflow/core/api/user_session.dart';

class EmployeeModel {
  final String id;

  /// The id of their login, as opposed to [id].
  final String userId;

  /// The short code people know, such as EMP-014.
  final String employeeCode;
  final String firstName;
  final String lastName;
  final String email;
  final String designation;
  final String department;
  final String phone;
  final List<dynamic> roles;
  final DateTime? joined;
  final String departmentId;
  final String designationId;

  /// Their own hours, such as "09:30", or empty when they follow the company.
  final String shiftStart;
  final String shiftEnd;

  /// The role as text on the employee record. The [roles] decide what they may
  /// do; this is only shown.
  final String roleText;

  /// What was granted on top of the roles, such as "Create task".
  final List<String> extraPermissions;

  EmployeeModel({
    required this.id,
    this.userId = '',
    this.joined,
    this.departmentId = '',
    this.designationId = '',
    this.shiftStart = '',
    this.shiftEnd = '',
    this.roleText = '',
    this.extraPermissions = const [],
    this.employeeCode = '',
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.designation,
    required this.department,
    required this.phone,
    this.roles = const [],
  });

  String get fullName => "$firstName $lastName".trim();

  List<String> get roleNames {
    final names = [
      for (final role in roles)
        ((role is Map ? role['name'] : role) ?? '').toString(),
    ].where((name) => name.isNotEmpty).toList();
    return names.isEmpty ? const ['Employee'] : names;
  }

  /// Whether [roleText] names one of the [roles], and not a job title.
  bool get roleTextIsRole {
    final text = roleText.trim().toLowerCase();
    return text.isEmpty ||
        text == 'employee' ||
        roleNames.any((name) => name.trim().toLowerCase() == text);
  }

  /// Everybody is an employee, so any other role says more about them.
  String get mainRole => roleNames.firstWhere(
    (name) => name.toLowerCase() != 'employee',
    orElse: () => roleNames.first,
  );

  static List<EmployeeModel> parse(List<dynamic> data) => data
      .whereType<Map>()
      .map((e) => EmployeeModel.fromJson(Map<String, dynamic>.from(e)))
      .toList();

  /// The server keeps the person's name, email and phone under `user`, and
  /// sends department and designation as `{id, name}`.
  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map ? json['user'] as Map : const {};
    String text(String key) => (json[key] ?? user[key] ?? '').toString();
    String named(String key, String fallback) {
      final value = json[key];
      final name = (value is Map ? value['name'] : value)?.toString() ?? '';
      return name.isEmpty ? fallback : name;
    }

    String idOf(String key) {
      final value = json[key];
      return (json['${key}Id'] ?? (value is Map ? value['id'] : null) ?? '')
          .toString();
    }

    final roles = json['roles'] ?? user['roles'];
    final permissions = user['permissions'];
    return EmployeeModel(
      id: text('id'),
      userId: (json['userId'] ?? user['id'] ?? '').toString(),
      joined: DateTime.tryParse(text('hireDate')),
      departmentId: idOf('department'),
      designationId: idOf('designation'),
      shiftStart: text('startTime'),
      shiftEnd: text('endTime'),
      roleText: (json['role'] ?? '').toString(),
      extraPermissions: [
        if (permissions is List)
          for (final p in permissions.whereType<Map>())
            UserSession.titleCase('${p['action']} ${p['resource']}'),
      ],
      employeeCode: text('employeeCode'),
      firstName: text('firstName'),
      lastName: text('lastName'),
      email: text('email'),
      designation: named('designation', 'Employee'),
      department: named('department', 'General'),
      phone: text('phone'),
      roles: roles is List ? roles : const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeCode': employeeCode,
      'firstName': firstName,
      'lastName': lastName,
      'email': email,
      'designation': designation,
      'department': department,
      'phone': phone,
      'roles': roles,
    };
  }
}
