import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/features/auth/pages/verify_email_screen.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Asks for an email address, sends a code to it and opens the page to enter
/// that code.
class EmailCodeForm extends StatefulWidget {
  /// What to say when there is no account for the address.
  final String? notFoundMessage;
  const EmailCodeForm({super.key, this.notFoundMessage});

  @override
  State<EmailCodeForm> createState() => _EmailCodeFormState();
}

class _EmailCodeFormState extends State<EmailCodeForm> {
  final _email = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showMessage(context, 'Please enter a valid email address.', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.sendPasswordOtp(email);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: email)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final notFound = e.statusCode == 404 ? widget.notFoundMessage : null;
      showMessage(context, notFound ?? e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const FieldLabel('Email'),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _send(),
        autocorrect: false,
        decoration: const InputDecoration(hintText: 'name@company.com'),
      ),
      Gap.l,
      AppButton('Send code', busy: _busy, onPressed: _send),
    ],
  );
}
