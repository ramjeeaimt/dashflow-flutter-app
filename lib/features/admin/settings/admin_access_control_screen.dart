import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/employees/models/employee_model.dart';
import 'package:dashflow/features/employees/pages/edit_roles_sheet.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Who has which role, and who was given more than their role allows. What a
/// role allows, and extra permissions, are changed on the website.
class AdminAccessControlScreen extends StatefulWidget {
  const AdminAccessControlScreen({super.key});

  @override
  State<AdminAccessControlScreen> createState() =>
      _AdminAccessControlScreenState();
}

class _AdminAccessControlScreenState extends State<AdminAccessControlScreen> {
  UserSession? _session;
  List<EmployeeModel> _people = [];
  String _search = '';
  String? _role;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    UserSession.load().then((session) {
      if (mounted) setState(() => _session = session);
    });
  }

  Future<void> _changeRole(
    BuildContext sheetContext,
    EmployeeModel person,
  ) async {
    Navigator.pop(sheetContext);
    final changed = await showAppSheet<bool>(
      context,
      (_) => EditRolesSheet(person),
    );
    if (changed != true || !mounted) return;
    showMessage(context, 'Role changed.');
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final people = EmployeeModel.parse(await ApiService.getEmployees());
      if (mounted) setState(() => _people = people);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static bool _isAdmin(String role) => role.toLowerCase().contains('admin');

  @override
  Widget build(BuildContext context) {
    final roles = {for (final p in _people) ...p.roleNames}.toList()..sort();
    final search = _search.trim().toLowerCase();
    final shown = [
      for (final p in _people)
        if ((_role == null || p.roleNames.contains(_role)) &&
            '${p.fullName} ${p.email}'.toLowerCase().contains(search))
          p,
    ];
    final admins = _people.where((p) => p.roleNames.any(_isAdmin)).length;
    final extra = _people.where((p) => p.extraPermissions.isNotEmpty).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Roles and access')),
      body: Column(
        children: [
          Padding(
            padding: AppSpace.pageTop,
            child: Row(
              children: [
                Expanded(
                  child: SearchField(
                    hint: 'Search name or email',
                    onChanged: (v) => setState(() => _search = v),
                  ),
                ),
                Gap.s,
                FilterMenu<String?>(
                  tooltip: 'Filter by role',
                  options: {
                    null: 'All roles',
                    for (final role in roles) role: role,
                  },
                  selected: _role,
                  onChanged: (v) => setState(() => _role = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: AppListBody(
              onRefresh: _load,
              loading: _loading,
              error: _error,
              empty: shown.isEmpty
                  ? const EmptyState(
                      icon: Icons.group_outlined,
                      title: 'Nobody found',
                    )
                  : null,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.l),
                    child: StatStrip([
                      ('${_people.length}', 'People', AppColors.primary),
                      ('$admins', 'Admins', AppColors.accent),
                      ('$extra', 'Extra access', AppColors.warning),
                    ]),
                  ),
                ),
                AppSliverGroup(
                  count: shown.length,
                  builder: (_, i) => _buildRow(shown[i]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rolePill(EmployeeModel person) => Pill(
    person.mainRole,
    _isAdmin(person.mainRole) ? AppColors.accent : AppColors.primary,
  );

  Widget _buildRow(EmployeeModel person) {
    final extra = person.extraPermissions.length;
    return AppRow(
      leading: Avatar(person.fullName),
      title: person.fullName,
      subtitle: extra == 0
          ? person.email
          : '$extra extra permission${extra == 1 ? '' : 's'}',
      trailing: _rolePill(person),
      onTap: () => _showPerson(person),
    );
  }

  void _showPerson(EmployeeModel person) => showAppSheet<void>(
    context,
    (sheetContext) => AppSheet(
      title: person.fullName,
      subtitle: person.email,
      badge: _rolePill(person),
      children: [
        const Divider(),
        Gap.s,
        AppField('Roles', person.roleNames.join(', ')),
        AppField('Department', person.department),
        AppField('Designation', person.designation),
        Gap.m,
        const FieldLabel('Extra permissions'),
        if (person.extraPermissions.isEmpty)
          const Text(
            'None. Only what the role allows.',
            style: AppText.secondary,
          )
        else
          Wrap(
            spacing: AppSpace.s,
            runSpacing: AppSpace.s,
            children: [
              for (final permission in person.extraPermissions)
                Pill(permission, AppColors.warning),
            ],
          ),
        if (EditRolesSheet.allowed(_session, person)) ...[
          Gap.xl,
          AppButton(
            'Change role',
            onPressed: () => _changeRole(sheetContext, person),
          ),
        ],
      ],
    ),
  );
}
