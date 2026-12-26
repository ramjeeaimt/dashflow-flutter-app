import 'package:flutter/material.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:intl/intl.dart';
import '../models/employee_model.dart';
import 'add_employee_sheet.dart';
import 'edit_employee_sheet.dart';
import 'edit_roles_sheet.dart';

class EmployeesListScreen extends StatefulWidget {
  const EmployeesListScreen({super.key});

  @override
  State<EmployeesListScreen> createState() => _EmployeesListScreenState();
}

class _EmployeesListScreenState extends State<EmployeesListScreen> {
  List<EmployeeModel> employees = [];
  bool isLoading = true;
  String searchQuery = '';

  String? _error;
  UserSession? _session;
  String? _department;

  @override
  void initState() {
    super.initState();
    _fetchEmployees();
    UserSession.load().then((session) {
      if (!mounted || session == null) return;
      setState(() => _session = session);
    });
  }

  bool _can(String action) => _session?.can(action, 'employee') ?? false;

  /// Opens [form] in place of the details, and reloads when it saved.
  Future<void> _change(
    BuildContext sheetContext,
    Widget form,
    String done,
  ) async {
    Navigator.pop(sheetContext);
    final changed = await showAppSheet<bool>(context, (_) => form);
    if (changed != true || !mounted) return;
    showMessage(context, done);
    _fetchEmployees();
  }

  Future<void> _fetchEmployees() async {
    setState(() {
      isLoading = true;
      _error = null;
    });
    try {
      final list = await ApiService.getEmployees();
      if (!mounted) return;
      setState(() => employees = EmployeeModel.parse(list));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        employees = [];
        _error = e.isForbidden
            ? 'Only managers and HR can see the employee directory.'
            : e.message;
      });
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  List<EmployeeModel> get filteredEmployees {
    final search = searchQuery.trim().toLowerCase();
    return employees
        .where(
          (e) =>
              (_department == null || e.department == _department) &&
              '${e.fullName} ${e.employeeCode} ${e.department}'
                  .toLowerCase()
                  .contains(search),
        )
        .toList();
  }

  Future<void> _showAddEmployeeSheet() async {
    final added = await showAppSheet<bool>(
      context,
      (_) => const AddEmployeeSheet(),
    );
    if (added != true || !mounted) return;
    showMessage(context, 'Employee added.');
    _fetchEmployees();
  }

  Future<void> _delete(BuildContext sheetContext, EmployeeModel person) async {
    final sure = await confirmAction(
      context,
      title: 'Remove ${person.fullName}?',
      message: 'They will no longer be on the employee list.',
      action: 'Remove',
      danger: true,
    );
    if (!sure || !mounted) return;
    if (sheetContext.mounted) Navigator.pop(sheetContext);
    try {
      await ApiService.deleteEmployee(person.id);
      if (!mounted) return;
      showMessage(context, '${person.fullName} was removed.');
      _fetchEmployees();
    } catch (e) {
      if (mounted) showMessage(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = filteredEmployees;
    final departments = {for (final e in employees) e.department}.toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Team'),
        actions: [
          if (_can('create'))
            AppButton(
              'Add',
              icon: Icons.add_rounded,
              kind: AppButtonKind.soft,
              small: true,
              onPressed: _showAddEmployeeSheet,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: AppSpace.pageTop,
            child: Row(
              children: [
                Expanded(
                  child: SearchField(
                    hint: 'Search name or code',
                    onChanged: (val) => setState(() => searchQuery = val),
                  ),
                ),
                Gap.s,
                FilterMenu<String?>(
                  tooltip: 'Filter by department',
                  options: {
                    null: 'All departments',
                    for (final name in departments) name: name,
                  },
                  selected: _department,
                  onChanged: (v) => setState(() => _department = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppListBody(
              onRefresh: _fetchEmployees,
              loading: isLoading,
              error: _error,
              empty: shown.isEmpty
                  ? const EmptyState(
                      icon: Icons.group_outlined,
                      title: 'Nobody found',
                    )
                  : null,
              slivers: [
                AppSliverGroup(
                  count: shown.length,
                  builder: (_, i) {
                    final person = shown[i];
                    return AppRow(
                      leading: Avatar(person.fullName),
                      title: person.fullName,
                      subtitle: '${person.designation} · ${person.department}',
                      trailing: Text(
                        person.employeeCode,
                        style: AppText.caption,
                      ),
                      onTap: () => _showPerson(person),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showPerson(EmployeeModel person) => showAppSheet<void>(
    context,
    (sheetContext) => AppSheet(
      title: person.fullName,
      subtitle: person.designation,
      children: [
        const Divider(),
        Gap.s,
        if (person.employeeCode.isNotEmpty)
          AppField('Employee code', person.employeeCode),
        AppField('Department', person.department),
        if (person.email.isNotEmpty) AppField('Email', person.email),
        if (person.phone.isNotEmpty) AppField('Phone', person.phone),
        if (person.joined != null)
          AppField('Joined', DateFormat('d MMM yyyy').format(person.joined!)),
        AppField('Role', person.roleNames.join(', ')),
        if (_can('update')) ...[
          Gap.l,
          AppButton(
            'Edit details',
            onPressed: () => _change(
              sheetContext,
              EditEmployeeSheet(person),
              'Details saved.',
            ),
          ),
        ],
        if (EditRolesSheet.allowed(_session, person)) ...[
          Gap.m,
          AppButton(
            'Change role',
            kind: AppButtonKind.soft,
            onPressed: () =>
                _change(sheetContext, EditRolesSheet(person), 'Role changed.'),
          ),
        ],
        if (_can('delete') && person.userId != _session?.id) ...[
          Gap.m,
          AppButton(
            'Remove from team',
            kind: AppButtonKind.dangerSoft,
            onPressed: () => _delete(sheetContext, person),
          ),
        ],
      ],
    ),
  );
}
