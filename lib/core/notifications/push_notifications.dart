import 'dart:io';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dashflow/company/pages/notifications_page.dart';
import 'package:dashflow/core/api/api_service.dart';
import 'package:dashflow/core/notifications/arrival_alert.dart';
import 'package:dashflow/core/notifications/task_alarm.dart';
import 'package:dashflow/features/task/task_page.dart';
import 'package:dashflow/firebase_options.dart';
import 'package:dashflow/main.dart';

const _channel = AndroidNotificationChannel(
  'dashflow_alerts',
  'Dashflow alerts',
  description: 'Attendance, tasks, and company updates',
  importance: Importance.high,
);

bool get pushSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Runs in its own isolate after the process has been killed. Plugins are
  // not registered until this call, so the alarm cannot be shown without it.
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (!pushSupported) return;
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (TaskAlarm.isAlarm(message)) {
    await TaskAlarm.onRemote(message);
    return;
  }
  if (ArrivalAlert.isArrival(message)) {
    await ArrivalAlert.onRemote(message);
  }
}

class PushNotifications {
  static bool openInboxOnLaunch = false;
  static bool _ready = false;

  static Future<void> setup() async {
    if (!pushSupported || _ready) return;
    _ready = true;
    try {
      await _setup();
    } catch (e) {
      debugPrint('Push setup failed: $e');
    }
  }

  static Future<void> _setup() async {
    final messaging = FirebaseMessaging.instance;
    // The app draws its own card and plays the matching tone, so iOS must
    // not also present the system banner while the app is open.
    await messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: true,
      sound: false,
    );

    TaskAlarm.openTasks = _openTasks;
    TaskAlarm.onOtherTap = _openInbox;
    TaskAlarm.onArrivalTap = ArrivalAlert.presentFromPayload;
    TaskAlarm.watchAppLifecycle();
    ArrivalAlert.watchAppLifecycle();
    await TaskAlarm.ensureLocal();
    await ArrivalAlert.ensureChannels();
    await ArrivalAlert.captureLaunch();
    await ArrivalAlert.listenNative();
    await taskAlarmPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    FirebaseMessaging.onMessage.listen((message) async {
      if (TaskAlarm.isAlarm(message)) {
        await TaskAlarm.onRemote(message);
        return;
      }
      if (ArrivalAlert.isArrival(message)) {
        await ArrivalAlert.onRemote(message);
        return;
      }
      await _showForeground(message);
    });
    FirebaseMessaging.onMessageOpenedApp.listen(_onOpened);
    final initial = await messaging.getInitialMessage();
    if (initial != null) _onOpened(initial);

    // The API stores an FCM registration token. onRegistered yields an
    // installation id, which this backend cannot send to.
    // ignore: deprecated_member_use
    messaging.onTokenRefresh.listen((token) {
      syncWithAccount(token: token);
    });

    // Last, because these wait for the user to answer.
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    await TaskAlarm.ensureLocal(requestPermissions: true);
  }

  /// Call once the home screen is on screen. Opens whatever a notification tap
  /// asked for while the app was still starting.
  static void onShellReady() {
    TaskAlarm.markNavigationReady();
    if (openInboxOnLaunch) {
      openInboxOnLaunch = false;
      _openInbox();
    }
    ArrivalAlert.flush();
  }

  /// Sends this device's FCM token when someone is signed in.
  static Future<void> syncWithAccount({String? token}) async {
    if (!pushSupported) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final auth = prefs.getString('token');
      if (auth == null || auth.isEmpty) return;

      final fcm = token ?? await _registrationToken();
      if (fcm == null || fcm.isEmpty) return;

      final platform = Platform.isIOS ? 'ios' : 'android';
      await ApiService.saveFcmToken(fcm, platform, _deviceId(prefs));
      await prefs.setString('fcm_token', fcm);
      // Arm the system alarm now, so it keeps firing after this process is gone.
      await TaskAlarm.pull(presentIfActive: true);
    } catch (e) {
      debugPrint('Push token sync failed: $e');
    }
  }

  /// Drops the token on the server before the session is cleared.
  static Future<void> unregister() async {
    // Nothing may open on top of the login screen.
    TaskAlarm.navigationReady = false;
    if (!pushSupported) return;
    await TaskAlarm.cancel();
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('fcm_token');
      final fcm = saved ?? await _registrationToken();
      if (fcm != null && fcm.isNotEmpty) {
        await ApiService.removeFcmToken(fcm);
      }
      // ignore: deprecated_member_use
      await FirebaseMessaging.instance.deleteToken();
      await prefs.remove('fcm_token');
    } catch (e) {
      debugPrint('Push unregister failed: $e');
    }
  }

  static Future<String?> _registrationToken() async {
    if (Platform.isIOS) {
      String? apns;
      for (var i = 0; i < 6 && apns == null; i++) {
        apns = await FirebaseMessaging.instance.getAPNSToken();
        if (apns == null) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
    }
    // ignore: deprecated_member_use
    return FirebaseMessaging.instance.getToken();
  }

  static String _deviceId(SharedPreferences prefs) {
    final existing = prefs.getString('push_device_id');
    if (existing != null && existing.isNotEmpty) return existing;
    final id = 'device-${DateTime.now().microsecondsSinceEpoch}';
    prefs.setString('push_device_id', id);
    return id;
  }

  static Future<void> _showForeground(RemoteMessage message) async {
    final title = message.notification?.title;
    final body = message.notification?.body;
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }
    await taskAlarmPlugin.show(
      id: message.hashCode,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/launcher_icon',
          playSound: true,
          enableVibration: true,
          vibrationPattern: Int64List.fromList([0, 280, 120, 280]),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }

  static void _onOpened(RemoteMessage message) {
    if (TaskAlarm.isAlarm(message)) {
      final count = int.tryParse(message.data['count'] ?? '') ?? 1;
      final taskId = message.data['taskId'];
      _openTasks(count <= 1 ? taskId : null);
      return;
    }
    if (ArrivalAlert.isArrival(message)) {
      ArrivalAlert.presentFromPayload({
        'type': message.data['type'],
        'tone': message.data['tone'],
        'title': message.data['title'] ?? message.notification?.title,
        'body': message.data['body'] ?? message.notification?.body,
        'taskId': message.data['taskId'],
      });
      return;
    }
    _openInbox();
  }

  static void _openTasks(String? taskId) {
    final nav = navigatorKey.currentState;
    if (nav == null || !TaskAlarm.navigationReady) {
      TaskAlarm.openOnLaunch = true;
      TaskAlarm.pendingTaskId = taskId;
      return;
    }
    nav.push(MaterialPageRoute(builder: (_) => TaskPage(focusTaskId: taskId)));
  }

  static void _openInbox() {
    final nav = navigatorKey.currentState;
    if (nav == null || !TaskAlarm.navigationReady) {
      openInboxOnLaunch = true;
      return;
    }
    nav.push(MaterialPageRoute(builder: (_) => const NotificationsPage()));
  }
}
