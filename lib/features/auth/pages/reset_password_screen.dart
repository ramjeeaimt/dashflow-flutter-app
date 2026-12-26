import 'package:flutter/material.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/features/auth/widgets/auth_page.dart';
import 'package:dashflow/shared/ui/app_ui.dart';

class ResetPasswordScreen extends StatefulWidget {
  final String email;
  final String otp;

  const ResetPasswordScreen({
    super.key,
    required this.email,
    required this.otp,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  bool _busy = false;

  Future<void> _save() async {
    final password = _newPasswordController.text;
    if (password.length < 6) {
      _showMessage(
        'The password must be at least 6 characters.',
        isError: true,
      );
      return;
    }
    if (password != _confirmPasswordController.text) {
      _showMessage('The two passwords do not match.', isError: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.resetPassword(
        email: widget.email,
        otp: widget.otp,
        newPassword: password,
      );
      if (!mounted) return;
      _showMessage('Password saved. Please sign in with it.');
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      _showMessage(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (mounted) showMessage(context, message, error: isError);
  }

  @override
  void dispose() {
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: 'Set a new password',
    subtitle: 'At least 6 characters.',
    children: [
      const FieldLabel('New password'),
      PasswordField(
        controller: _newPasswordController,
        hint: 'New password',
        action: TextInputAction.next,
      ),
      Gap.m,
      const FieldLabel('New password again'),
      PasswordField(
        controller: _confirmPasswordController,
        hint: 'New password again',
        action: TextInputAction.done,
        onSubmitted: _busy ? null : _save,
      ),
      Gap.l,
      AppButton('Save password', busy: _busy, onPressed: _save),
      Gap.s,
      TextButton(
        onPressed: () =>
            Navigator.of(context).popUntil((route) => route.isFirst),
        child: const Text('Back to sign in'),
      ),
    ],
  );
}
