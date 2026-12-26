import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/features/employees/pages/employee_form_fields.dart';
import 'package:dashflow/shared/ui/app_ui.dart';

/// Form for a new employee. Closes with `true` once the server has saved it.
class AddEmployeeSheet extends StatefulWidget {
  const AddEmployeeSheet({super.key});

  /// `EMP-009` becomes `EMP-010`. Empty when [last] has no number to count on.
  static String nextCode(String? last) {
    final match = RegExp(r'^(.*?)(\d+)$').firstMatch((last ?? '').trim());
    if (match == null) return '';
    final digits = match.group(2)!;
    final next = (int.parse(digits) + 1).toString();
    return '${match.group(1)}${next.padLeft(digits.length, '0')}';
  }

  @override
  State<AddEmployeeSheet> createState() => _AddEmployeeSheetState();
}

class _AddEmployeeSheetState extends State<AddEmployeeSheet> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  List<Map> _departments = [];
  List<Map> _designations = [];
  String? _departmentId;
  String? _designationId;
  DateTime _hireDate = DateTime.now();
  bool _hidePassword = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadChoices();
  }

  @override
  void dispose() {
    for (final c in [_code, _firstName, _lastName, _email, _phone, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadChoices() async {
    Future<T?> attempt<T>(Future<T> request) async {
      try {
        return await request;
      } catch (e) {
        debugPrint('Employee form choices unavailable: $e');
        return null;
      }
    }

    final (departments, designations, lastCode) = await (
      attempt(ApiService.getDepartments()),
      attempt(ApiService.getDesignations()),
      attempt(ApiService.getLastEmployeeCode()),
    ).wait;
    if (!mounted) return;
    setState(() {
      _departments = (departments ?? []).whereType<Map>().toList();
      _designations = (designations ?? []).whereType<Map>().toList();
      if (_code.text.isEmpty) _code.text = AddEmployeeSheet.nextCode(lastCode);
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.createEmployee(
        employeeCode: _code.text.trim(),
        firstName: _firstName.text.trim(),
        lastName: _lastName.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        password: _password.text,
        hireDate: DateFormat('yyyy-MM-dd').format(_hireDate),
        departmentId: _departmentId,
        designationId: _designationId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      // Shown inside the sheet: a snackbar would be hidden behind it.
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickHireDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _hireDate,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null && mounted) setState(() => _hireDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: AppSheet(
        title: 'Add employee',
        children: [
          EmployeeFields.pair(
            EmployeeFields.text(_firstName, 'First name'),
            EmployeeFields.text(_lastName, 'Last name'),
          ),
          EmployeeFields.text(
            _email,
            'Email',
            keyboard: TextInputType.emailAddress,
            validator: (v) =>
                (v ?? '').contains('@') ? null : 'Enter a valid email',
          ),
          EmployeeFields.pair(
            EmployeeFields.text(_phone, 'Phone', keyboard: TextInputType.phone),
            EmployeeFields.text(_code, 'Employee code'),
          ),
          if (_departments.isNotEmpty)
            EmployeeFields.choice(
              'Department',
              _departments,
              onChanged: (id) => _departmentId = id,
            ),
          if (_designations.isNotEmpty)
            EmployeeFields.choice(
              'Designation',
              _designations,
              onChanged: (id) => _designationId = id,
            ),
          EmployeeFields.picker(
            'Joining date',
            DateFormat('d MMM yyyy').format(_hireDate),
            Icons.calendar_today_outlined,
            _pickHireDate,
          ),
          TextFormField(
            controller: _password,
            obscureText: _hidePassword,
            validator: (v) =>
                (v ?? '').length < 6 ? 'At least 6 characters' : null,
            decoration: InputDecoration(
              labelText: 'First password',
              suffixIcon: ShowPasswordButton(
                hidden: _hidePassword,
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
          if (_error != null) ...[Gap.m, InlineNote(_error!)],
          Gap.l,
          AppButton('Add employee', busy: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
