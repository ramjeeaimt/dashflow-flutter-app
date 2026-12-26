import 'dart:async';

import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/core/notifications/push_notifications.dart';
import 'package:dashflow/core/setup/onboarding_screen.dart';
import 'package:dashflow/features/auth/pages/login_screen.dart';
import 'package:dashflow/shared/components/bottom_bar.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _openFirstPage();
  }

  Future<void> _openFirstPage() async {
    // Long enough for the logo not to flash by.
    final logo = Future<void>.delayed(const Duration(milliseconds: 700));
    await ApiService.removeLegacyLocalData();
    final prefs = await SharedPreferences.getInstance();
    final session = await UserSession.load();
    await logo;
    if (!mounted) return;

    final signedIn = (prefs.getString('token') ?? '').isNotEmpty;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => signedIn
            ? homeFor(session)
            : ApiService.introSeen(prefs)
            ? const LoginScreen()
            : const OnboardingScreen(),
      ),
    );
    if (!signedIn) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      PushNotifications.onShellReady();
      // Not awaited before opening the app: a slow network must not keep
      // the user on the splash screen.
      unawaited(PushNotifications.syncWithAccount());
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.card,
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/images/logo.png', height: 88),
          Gap.l,
          const Text('Dashflow', style: AppText.heading),
        ],
      ),
    ),
  );
}
