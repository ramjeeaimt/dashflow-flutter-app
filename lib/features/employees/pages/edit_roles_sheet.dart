import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/features/employees/models/employee_model.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Chooses the roles of a person. Closes with `true` once the server has saved
/// them.
class EditRolesSheet extends StatefulWidget {
  final EmployeeModel person;
  const EditRolesSheet(this.person, {super.key});

  /// Only admins hand out roles. Nobody changes their own, so an admin cannot
  /// lock themselves out, and the server drops the Super Admin role from
  /// anyone whose roles are saved.
  static bool allowed(UserSession? session, EmployeeModel person) =>
      session != null &&
      session.isAdmin &&
      person.userId.isNotEmpty &&
      person.userId != session.id &&
      !person.roleNames.any(_isReserved);

  static bool _isReserved(String role) =>
      role.trim().toLowerCase() == 'super admin';

  @override
  State<EditRolesSheet> createState() => _EditRolesSheetState();
}

class _EditRolesSheetState extends State<EditRolesSheet> {
  /// The roles there are, by id. Null while loading.
  Map<String, String>? _roles;
  late final Map<String, String> _before = _named(widget.person.roles);
  late final Set<String> _chosen = _before.keys.toSet();
  bool _saving = false;
  String? _loadError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Everybody is an employee, and the server always adds that role itself.
  static Map<String, String> _named(List<dynamic> roles) => {
    for (final role in roles.whereType<Map>())
      if (role['id'] != null &&
          '${role['name']}'.trim().toLowerCase() != 'employee' &&
          !EditRolesSheet._isReserved('${role['name']}'))
        '${role['id']}': '${role['name']}',
  };

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final roles = _named(await ApiService.getRoles());
      // Some shared roles are not on the company's list.
      if (mounted) setState(() => _roles = {..._before, ...roles});
    } catch (e) {
      if (mounted) setState(() => _loadError = e.toString());
    }
  }

  Future<void> _save() async {
    final person = widget.person;
    if (_chosen.length == _before.length && _chosen.containsAll(_before.keys)) {
      return Navigator.pop(context, false);
    }
    final names = [for (final id in _chosen) _roles![id]!];
    final admin = names.any((name) => name.toLowerCase() == 'admin');
    final sure = await confirmAction(
      context,
      title: 'Change the role?',
      message:
          '${person.fullName} will be '
          '${names.isEmpty ? 'Employee' : names.join(', ')}. '
          '${admin ? 'An admin sees and changes everything, also salaries. ' : ''}'
          'They and the admins get a message about it.',
      action: 'Change',
      danger: admin,
    );
    if (!sure || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.updateEmployee(person.id, {
        'roleIds': _chosen.toList(),
        // The record also has the role as text. Some companies keep a job
        // title there, which must stay.
        if (person.roleTextIsRole)
          'role': names.isEmpty ? 'Employee' : names.first,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = _roles;
    final error = _loadError;
    return AppSheet(
      title: 'Change role',
      subtitle: widget.person.fullName,
      children: [
        if (error != null)
          EmptyState.error(error, onRetry: _load)
        else if (roles == null)
          const Center(child: AppLoader())
        else ...[
          AppGroup(
            children: [
              const AppRow(
                title: 'Employee',
                subtitle: 'Everyone has this role',
                trailing: Checkbox(value: true, onChanged: null),
              ),
              for (final MapEntry(key: id, value: name) in roles.entries)
                AppRow(
                  title: name,
                  trailing: Checkbox(
                    semanticLabel: name,
                    value: _chosen.contains(id),
                    onChanged: _saving ? null : (_) => _toggle(id),
                  ),
                  onTap: _saving ? null : () => _toggle(id),
                ),
            ],
          ),
          if (_error != null) ...[Gap.m, InlineNote(_error!)],
          Gap.l,
          AppButton('Save role', busy: _saving, onPressed: _save),
        ],
      ],
    );
  }

  void _toggle(String id) => setState(
    () => _chosen.contains(id) ? _chosen.remove(id) : _chosen.add(id),
  );
}
