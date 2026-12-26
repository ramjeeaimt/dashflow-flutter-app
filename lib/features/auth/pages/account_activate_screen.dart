import 'package:dashflow/features/auth/widgets/auth_page.dart';
import 'package:dashflow/features/auth/widgets/email_code_form.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// First sign-in for someone their company has invited. The account already
/// exists on the server, so activating means proving the email address with a
/// code and then choosing a password.
class ActivateAccountPage extends StatelessWidget {
  const ActivateAccountPage({super.key});

  @override
  Widget build(BuildContext context) => const AuthPage(
    title: 'Activate your account',
    subtitle:
        'Enter the email your company invited you with. '
        'We will send a code to set your password.',
    children: [
      EmailCodeForm(
        notFoundMessage:
            'No account was found for this email. '
            'Please ask your company to invite you first.',
      ),
      Gap.l,
      Text(
        'Trouble activating? Please contact your HR team.',
        textAlign: TextAlign.center,
        style: AppText.secondary,
      ),
    ],
  );
}
