import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/features/auth/widgets/auth_page.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'reset_password_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  /// Where the code was sent.
  final String email;

  const VerifyEmailScreen({super.key, required this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  // Creating focus nodes and controllers for 6 boxes
  final List<FocusNode> _focusNodes = List.generate(6, (index) => FocusNode());
  final List<TextEditingController> _controllers = List.generate(
    6,
    (index) => TextEditingController(),
  );

  // The server sends a new code each time, so keep people from asking for
  // several at once and then typing an old one.
  static const _resendWait = 30;
  int _resendIn = _resendWait;
  bool _resending = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _resendIn = _resendWait);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendIn <= 1) timer.cancel();
      if (mounted) setState(() => _resendIn--);
    });
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await ApiService.sendPasswordOtp(widget.email);
      for (final controller in _controllers) {
        controller.clear();
      }
      _showMessage('A new code was sent to ${widget.email}.');
      if (mounted) _startCountdown();
    } catch (e) {
      _showMessage(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _continue() {
    final code = _controllers.map((c) => c.text).join();
    if (code.length != 6) {
      _showMessage('Please enter all 6 digits of the code.', isError: true);
      return;
    }
    // The server checks the code together with the new password. This page
    // stays below, so a wrong code can be corrected by going back.
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ResetPasswordScreen(email: widget.email, otp: code),
      ),
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (mounted) showMessage(context, message, error: isError);
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (var node in _focusNodes) {
      node.dispose();
    }
    for (var controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onChanged(String value, int index) {
    if (value.isNotEmpty) {
      if (index < 5) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    } else {
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
    }
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: 'Enter the code',
    subtitle: 'Sent to ${widget.email}. It works for 5 minutes.',
    children: [
      Row(
        children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) Gap.s,
            Expanded(
              child: TextField(
                controller: _controllers[i],
                focusNode: _focusNodes[i],
                autofocus: i == 0,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: AppText.number,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(1),
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: (value) => _onChanged(value, i),
                decoration: const InputDecoration(
                  contentPadding: EdgeInsets.symmetric(vertical: AppSpace.m),
                ),
              ),
            ),
          ],
        ],
      ),
      Gap.l,
      AppButton('Continue', onPressed: _continue),
      Gap.s,
      TextButton(
        onPressed: _resendIn > 0 || _resending ? null : _resend,
        child: Text(
          _resending
              ? 'Sending...'
              : _resendIn > 0
              ? 'Send a new code in ${_resendIn}s'
              : 'Send a new code',
        ),
      ),
    ],
  );
}
