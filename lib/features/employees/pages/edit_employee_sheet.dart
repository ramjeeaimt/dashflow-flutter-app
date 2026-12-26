import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/features/employees/models/employee_model.dart';
import 'package:dashflow/features/employees/pages/employee_form_fields.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Form to change a person's details. Closes with `true` once the server has
/// saved it. Email and phone are missing: the server ignores them here.
class EditEmployeeSheet extends StatefulWidget {
  final EmployeeModel person;
  const EditEmployeeSheet(this.person, {super.key});

  @override
  State<EditEmployeeSheet> createState() => _EditEmployeeSheetState();
}

class _EditEmployeeSheetState extends State<EditEmployeeSheet> {
  final _form = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: person.firstName);
  late final _lastName = TextEditingController(text: person.lastName);
  late final _code = TextEditingController(text: person.employeeCode);
  late String _departmentId = person.departmentId;
  late String _designationId = person.designationId;
  late DateTime? _joined = person.joined;
  late String _shiftStart = person.shiftStart;
  late String _shiftEnd = person.shiftEnd;

  // Null while loading, or when they could not be loaded.
  List<Map>? _departments;
  List<Map>? _designations;
  bool _saving = false;
  String? _error;

  EmployeeModel get person => widget.person;

  @override
  void initState() {
    super.initState();
    _loadChoices();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _loadChoices() async {
    Future<void> load(
      Future<List<dynamic>> request,
      void Function(List<Map>) show,
    ) async {
      try {
        final list = (await request).whereType<Map>().toList();
        if (mounted) setState(() => show(list));
      } catch (e) {
        debugPrint('Employee form choices unavailable: $e');
      }
    }

    await Future.wait([
      load(ApiService.getDepartments(), (list) => _departments = list),
      load(ApiService.getDesignations(), (list) => _designations = list),
    ]);
  }

  static String? _day(DateTime? date) =>
      date == null ? null : DateFormat('yyyy-MM-dd').format(date);

  /// Only what is different, so nothing else on the record is touched.
  Map<String, Object> get _changes {
    final now = {
      'firstName': _firstName.text.trim(),
      'lastName': _lastName.text.trim(),
      'employeeCode': _code.text.trim(),
      'departmentId': _departmentId,
      'designationId': _designationId,
      'hireDate': ?_day(_joined),
      'startTime': _shiftStart,
      'endTime': _shiftEnd,
    };
    final before = {
      'firstName': person.firstName,
      'lastName': person.lastName,
      'employeeCode': person.employeeCode,
      'departmentId': person.departmentId,
      'designationId': person.designationId,
      'hireDate': _day(person.joined),
      'startTime': person.shiftStart,
      'endTime': person.shiftEnd,
    };
    return {
      for (final MapEntry(:key, :value) in now.entries)
        if (value != before[key]) key: value,
    };
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_shiftStart.isEmpty != _shiftEnd.isEmpty) {
      setState(() => _error = 'Please choose both the start and the end.');
      return;
    }
    final changes = _changes;
    if (changes.isEmpty) return Navigator.pop(context, false);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.updateEmployee(person.id, changes);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      // Shown inside the sheet: a snackbar would be hidden behind it.
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickJoined() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _joined ?? now,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null && mounted) setState(() => _joined = picked);
  }

  Future<void> _pickTime(String current, ValueChanged<String> onPicked) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time(current) ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked == null || !mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    // The server reads hours and minutes of a 24-hour clock.
    setState(() => onPicked('${two(picked.hour)}:${two(picked.minute)}'));
  }

  static TimeOfDay? _time(String text) {
    final parts = text.split(':');
    final hour = int.tryParse(parts.first);
    final minute = parts.length < 2 ? null : int.tryParse(parts[1]);
    return hour == null || minute == null
        ? null
        : TimeOfDay(hour: hour, minute: minute);
  }

  String _clock(String text) => _time(text)?.format(context) ?? text;

  /// A field is required unless it was already empty.
  static String? Function(String?) _keep(String before) =>
      (value) => before.isEmpty ? null : EmployeeFields.required(value);

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: AppSheet(
      title: 'Edit details',
      subtitle: person.fullName,
      children: [
        EmployeeFields.pair(
          EmployeeFields.text(
            _firstName,
            'First name',
            validator: _keep(person.firstName),
          ),
          EmployeeFields.text(
            _lastName,
            'Last name',
            validator: _keep(person.lastName),
          ),
        ),
        EmployeeFields.text(
          _code,
          'Employee code',
          validator: _keep(person.employeeCode),
        ),
        if (_departments case final list?)
          EmployeeFields.choice(
            'Department',
            list,
            selected: _departmentId,
            onChanged: (id) => _departmentId = id ?? '',
          ),
        if (_designations case final list?)
          EmployeeFields.choice(
            'Designation',
            list,
            selected: _designationId,
            onChanged: (id) => _designationId = id ?? '',
          ),
        EmployeeFields.picker(
          'Joining date',
          _joined == null ? '' : DateFormat('d MMM yyyy').format(_joined!),
          Icons.calendar_today_outlined,
          _pickJoined,
        ),
        EmployeeFields.pair(
          EmployeeFields.picker(
            'Shift starts',
            _clock(_shiftStart),
            Icons.schedule_rounded,
            () => _pickTime(_shiftStart, (v) => _shiftStart = v),
          ),
          EmployeeFields.picker(
            'Shift ends',
            _clock(_shiftEnd),
            Icons.schedule_rounded,
            () => _pickTime(_shiftEnd, (v) => _shiftEnd = v),
          ),
        ),
        const Text(
          'Email and phone cannot be changed here.',
          style: AppText.caption,
        ),
        if (_error != null) ...[Gap.m, InlineNote(_error!)],
        Gap.l,
        AppButton('Save changes', busy: _saving, onPressed: _save),
      ],
    ),
  );
}
