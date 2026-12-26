import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:dashflow/core/notifications/push_notifications.dart';
import 'package:dashflow/core/theme/app_theme.dart';
import 'package:dashflow/core/setup/splash_screen.dart';
import 'package:dashflow/firebase_options.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  if (pushSupported) {
    // Push is an extra: the app must open even when Firebase cannot start.
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      firebaseReady = true;
    } catch (e) {
      debugPrint('Firebase could not start: $e');
    }
  }
  final GoogleMapsFlutterPlatform mapsImplementation =
      GoogleMapsFlutterPlatform.instance;
  if (mapsImplementation is GoogleMapsFlutterAndroid) {
    mapsImplementation.useAndroidViewSurface = true;
    try {
      await mapsImplementation.initializeWithRenderer(
        AndroidMapRenderer.latest,
      );
    } catch (e) {
      debugPrint("Renderer initialization failed: $e");
    }
  }
  runApp(const ProviderScope(child: MyApp()));
  // After the first screen, so permission questions never hold the app on a
  // blank page.
  if (firebaseReady) unawaited(PushNotifications.setup());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Dashflow',
      theme: AppTheme.light,
      debugShowCheckedModeBanner: false,
      // Very large system text would break the compact layout, so it is allowed
      // to grow only this far.
      builder: (context, child) =>
          MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
      home: const SplashScreen(),
    );
  }
}
