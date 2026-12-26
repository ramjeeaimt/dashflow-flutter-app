import 'dart:async';

import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/core/app_version.dart';
import 'package:dashflow/core/notifications/push_notifications.dart';
import 'package:dashflow/features/auth/pages/account_activate_screen.dart';
import 'package:dashflow/features/auth/pages/forgot_password_screen.dart';
import 'package:dashflow/features/auth/widgets/auth_page.dart';
import 'package:dashflow/shared/components/bottom_bar.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy) return;
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      showMessage(
        context,
        'Please enter your email and password.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await ApiService.login(email, password);
      final session = await UserSession.load();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => homeFor(session)),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        PushNotifications.onShellReady();
        unawaited(PushNotifications.syncWithAccount());
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, e.toString(), error: true);
    }
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => AuthPage(
    showLogo: true,
    title: 'Sign in to Dashflow',
    subtitle: 'Use the email your company added you with.',
    children: [
      const FieldLabel('Email'),
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autocorrect: false,
        decoration: const InputDecoration(hintText: 'name@company.com'),
      ),
      Gap.m,
      const FieldLabel('Password'),
      PasswordField(
        controller: _password,
        hint: 'Password',
        action: TextInputAction.done,
        onSubmitted: _login,
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => _open(const ForgotPasswordScreen()),
          child: const Text('Forgot password?'),
        ),
      ),
      Gap.xs,
      AppButton('Sign in', busy: _busy, onPressed: _login),
      Gap.m,
      AppButton(
        'First time here? Activate account',
        kind: AppButtonKind.outline,
        onPressed: () => _open(const ActivateAccountPage()),
      ),
      Gap.xl,
      const Text(
        'Version $appVersion',
        textAlign: TextAlign.center,
        style: AppText.caption,
      ),
    ],
  );
}
