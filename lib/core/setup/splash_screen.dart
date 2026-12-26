import 'dart:async';

import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/api/user_session.dart';
import 'package:dashflow/core/app_version.dart';
import 'package:dashflow/core/notifications/push_notifications.dart';
import 'package:dashflow/core/setup/onboarding_screen.dart';
import 'package:dashflow/features/auth/pages/login_screen.dart';
import 'package:dashflow/shared/components/bottom_bar.dart';
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    _intro.forward();
    _openFirstPage();
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  Future<void> _openFirstPage() async {
    // Long enough to see the name come in.
    final logo = Future<void>.delayed(const Duration(milliseconds: 1700));
    await ApiService.removeLegacyLocalData();
    final prefs = await SharedPreferences.getInstance();
    final session = await UserSession.load();
    await logo;
    if (!mounted) return;

    final signedIn = (prefs.getString('token') ?? '').isNotEmpty;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: animation.drive(
              Tween(
                begin: 0.94,
                end: 1.0,
              ).chain(CurveTween(curve: Curves.easeOutCubic)),
            ),
            child: child,
          ),
        ),
        pageBuilder: (_, _, _) => signedIn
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

  /// How far the part of the intro between [from] and [to] has come, 0 to 1.
  double _step(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      Interval(from, to, curve: curve).transform(_intro.value);

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      // The first frame looks like the native launch screen before it.
      backgroundColor: AppColors.primaryDark,
      body: AnimatedBuilder(
        animation: _intro,
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: _step(0, 0.6),
              child: const DecoratedBox(
                decoration: BoxDecoration(gradient: AppColors.splashGradient),
              ),
            ),
            Center(child: _buildLogoAndName()),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.xl),
                  child: Opacity(
                    opacity: _step(0.6, 0.9),
                    child: Text(
                      'Version $appVersion',
                      style: AppText.caption.tint(AppColors.onBrandMuted),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The logo grows a little past its size and settles. It moves up as the room
  /// for the name opens below it.
  Widget _buildLogoAndName() {
    const from = AppSize.splashLogo;
    const to = AppSize.splashLogoLarge;
    final grown = _step(0, 0.6, Curves.easeOutBack);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: AppShadow.raised,
          ),
          child: Image.asset(
            'assets/images/splash_logo.png',
            width: from + (to - from) * grown,
            filterQuality: FilterQuality.medium,
          ),
        ),
        Align(
          heightFactor: _step(0.1, 0.6),
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              Gap.xl,
              _zoomIn(
                _step(0.28, 0.72),
                Text(
                  'Dashflow',
                  style: AppText.display.tint(AppColors.primaryForeground),
                ),
              ),
              Gap.xs,
              _zoomIn(
                _step(0.45, 0.9),
                Text(
                  'Your workday in one place',
                  style: AppText.body.tint(AppColors.onBrandMuted),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _zoomIn(double shown, Widget child) => Opacity(
    opacity: shown,
    child: Transform.scale(scale: 0.6 + 0.4 * shown, child: child),
  );
}
