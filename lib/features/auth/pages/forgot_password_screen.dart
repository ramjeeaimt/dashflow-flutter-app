import 'package:dashflow/features/auth/widgets/auth_page.dart';
import 'package:dashflow/features/auth/widgets/email_code_form.dart';
import 'package:flutter/material.dart';

class ForgotPasswordScreen extends StatelessWidget {
  const ForgotPasswordScreen({super.key});

  @override
  Widget build(BuildContext context) => const AuthPage(
    title: 'Forgot password?',
    subtitle: 'We will email you a code to set a new one.',
    children: [EmailCodeForm()],
  );
}
