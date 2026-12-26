import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/features/auth/pages/login_screen.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';

/// Three pages about the app, shown once.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  static const _pages = [
    (
      'assets/images/logo2.png',
      'Mark attendance in one tap',
      'Check in and out from your phone and see your hours for the day.',
    ),
    (
      'assets/images/logo3.png',
      'Leave, payslips and tasks',
      'Apply for leave, read your payslips and finish your tasks.',
    ),
    (
      'assets/images/logo4.png',
      'Never miss an update',
      'Get told about new tasks, leave decisions and company news.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    ApiService.markIntroSeen();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    return Scaffold(
      appBar: AppBar(
        actions: [TextButton(onPressed: _finish, child: const Text('Skip'))],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (image, title, text) in _pages)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.xxl,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: Image.asset(image, height: 240)),
                          Gap.xxl,
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: AppText.heading,
                          ),
                          Gap.s,
                          Text(
                            text,
                            textAlign: TextAlign.center,
                            style: AppText.body.tint(AppColors.mutedForeground),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            PageDots(count: _pages.length, current: _page),
            Padding(
              padding: const EdgeInsets.all(AppSpace.xl),
              child: AppButton(
                last ? 'Get started' : 'Next',
                onPressed: last
                    ? _finish
                    : () => _controller.nextPage(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
