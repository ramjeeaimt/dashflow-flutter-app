import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Closes with `true` once the server has saved the new password.
class ChangePasswordSheet extends StatefulWidget {
  final String email;
  const ChangePasswordSheet({super.key, required this.email});

  @override
  State<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<ChangePasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService.changePassword(
        email: widget.email,
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: AppSheet(
      title: 'Change password',
      children: [
        _field(
          _current,
          'Current password',
          (v) => v.isEmpty ? 'Required' : null,
        ),
        _field(
          _next,
          'New password',
          (v) => v.length < 6 ? 'At least 6 characters' : null,
        ),
        _field(
          _confirm,
          'New password again',
          (v) => v != _next.text ? 'Passwords do not match' : null,
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.m),
            child: InlineNote(_error!),
          ),
        AppButton('Save password', busy: _saving, onPressed: _save),
      ],
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label,
    String? Function(String) check,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.m),
    child: TextFormField(
      controller: controller,
      obscureText: true,
      validator: (v) => check(v ?? ''),
      decoration: InputDecoration(labelText: label),
    ),
  );
}
