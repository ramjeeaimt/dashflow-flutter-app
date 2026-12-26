import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// The common shape of the sign-in pages: a title, one line of help, the form.
class AuthPage extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;

  /// Shows the logo, for the page people land on.
  final bool showLogo;

  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showLogo = false,
  });

  @override
  Widget build(BuildContext context) {
    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showLogo) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Image.asset(
              'assets/images/logo.png',
              height: 64,
              semanticLabel: 'Dashflow',
            ),
          ),
          Gap.l,
        ],
        Text(title, style: AppText.heading),
        Gap.xs,
        Text(subtitle, style: AppText.body.tint(AppColors.mutedForeground)),
        Gap.xxl,
        ...children,
      ],
    );
    const padding = EdgeInsets.all(AppSpace.xl);
    return Scaffold(
      appBar: showLogo ? null : AppBar(),
      body: SafeArea(
        child: showLogo
            ? Center(
                child: SingleChildScrollView(padding: padding, child: form),
              )
            : SingleChildScrollView(padding: padding, child: form),
      ),
    );
  }
}

/// A password input that can be made readable.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final TextInputAction? action;
  final VoidCallback? onSubmitted;
  const PasswordField({
    super.key,
    required this.controller,
    required this.hint,
    this.action,
    this.onSubmitted,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    obscureText: _hidden,
    textInputAction: widget.action,
    onSubmitted: (_) => widget.onSubmitted?.call(),
    decoration: InputDecoration(
      hintText: widget.hint,
      suffixIcon: ShowPasswordButton(
        hidden: _hidden,
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    ),
  );
}
