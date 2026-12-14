import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dashflow/company/pages/notifications_page.dart';
import 'package:dashflow/core/notifications/task_alarm.dart';
import 'package:dashflow/core/theme/app_colors.dart';
import 'package:dashflow/features/payslip/pages/payslip_list_screen.dart';
import 'package:dashflow/features/task/task_page.dart';
import 'package:dashflow/main.dart';

const _pendingKey = 'arrival_pending';

/// A one-time "you received something" alert. Salary slips, new tasks, and
/// other updates each use their own sound, their own vibration, and a card
/// drawn on top of the screen.
class ArrivalAlert {
  static bool _visible = false;
  static _ArrivalObserver? _observer;

  static bool isArrival(RemoteMessage message) {
    final kind = message.data['kind'];
    if (kind == 'arrival') return true;
    final tone = message.data['tone'];
    return tone == 'payslip' || tone == 'task' || tone == 'general';
  }

  static void watchAppLifecycle() {
    _observer ??= _ArrivalObserver();
    WidgetsBinding.instance.addObserver(_observer!);
  }

  static Future<void> ensureChannels() async {
    await TaskAlarm.ensureLocal();
    if (kIsWeb || !Platform.isAndroid) return;
    final android = taskAlarmPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final tone in _Tone.values) {
      await android?.createNotificationChannel(tone.channel);
    }
  }

  static Future<void> onRemote(RemoteMessage message) async {
    final title = _text(message.data['title'], message.notification?.title, 'New update');
    final body = _text(message.data['body'], message.notification?.body, '');
    final tone = _Tone.from(message.data['tone']);
    final taskId = message.data['taskId'];

    final resumed =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    // iOS already rings from the push itself while the app is closed.
    // Android needs us to post the notification, because the push is data-only
    // so this process can choose the sound and the vibration.
    final iosAlreadyRang = Platform.isIOS && message.notification != null && !resumed;
    if (!iosAlreadyRang) {
      await _ring(tone, title, body, taskId);
    }
    await _remember(tone, title, body, taskId);
    await flush();
  }

  /// Shows a card that was received while the app was closed or still on splash.
  static Future<void> flush() async {
    if (!TaskAlarm.navigationReady || navigatorKey.currentState == null || _visible) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) return;
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      data = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }
    await prefs.remove(_pendingKey);
    _showCard(
      tone: _Tone.from(data['tone']?.toString()),
      title: data['title']?.toString() ?? 'New update',
      body: data['body']?.toString() ?? '',
      taskId: data['taskId']?.toString(),
    );
  }

  /// A notification tap. The sound already played; this puts the card on screen.
  static void presentFromPayload(Map<String, dynamic> payload) {
    final tone = _Tone.from(payload['tone']?.toString());
    final title = payload['title']?.toString() ?? 'New update';
    final body = payload['body']?.toString() ?? '';
    final taskId = payload['taskId']?.toString();
    if (!TaskAlarm.navigationReady || navigatorKey.currentState == null) {
      _remember(tone, title, body, taskId);
      return;
    }
    _showCard(tone: tone, title: title, body: body, taskId: taskId);
  }

  /// Cold start from a notification tap, before the first frame.
  static Future<void> captureLaunch() async {
    final launch = await taskAlarmPlugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return;
    final raw = launch?.notificationResponse?.payload;
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded['kind'] == 'arrival') {
        presentFromPayload(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
  }

  static Future<void> _ring(
    _Tone tone,
    String title,
    String body,
    String? taskId,
  ) async {
    await ensureChannels();
    HapticFeedback.heavyImpact();
    await taskAlarmPlugin.show(
      id: tone.notificationId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          tone.channel.id,
          tone.channel.name,
          channelDescription: tone.channel.description,
          importance: Importance.max,
          priority: Priority.max,
          category: tone.category,
          fullScreenIntent: true,
          visibility: NotificationVisibility.public,
          playSound: true,
          sound: tone.androidSound,
          enableVibration: true,
          vibrationPattern: tone.vibration,
          icon: '@mipmap/launcher_icon',
          autoCancel: true,
          ticker: title,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: true,
          sound: tone.iosSound,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
      ),
      payload: jsonEncode({
        'kind': 'arrival',
        'tone': tone.key,
        'title': title,
        'body': body,
        'taskId': ?taskId,
      }),
    );
  }

  static Future<void> _remember(
    _Tone tone,
    String title,
    String body,
    String? taskId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pendingKey,
      jsonEncode({
        'tone': tone.key,
        'title': title,
        'body': body,
        'taskId': taskId,
      }),
    );
  }

  static void _showCard({
    required _Tone tone,
    required String title,
    required String body,
    String? taskId,
  }) {
    final nav = navigatorKey.currentState;
    if (nav == null || _visible) return;
    _visible = true;
    HapticFeedback.mediumImpact();
    nav
        .push(
          PageRouteBuilder(
            opaque: false,
            barrierDismissible: true,
            barrierColor: const Color(0x8A1D1C19),
            transitionDuration: const Duration(milliseconds: 280),
            pageBuilder: (_, _, _) => _ArrivalCard(
              tone: tone,
              title: title,
              body: body,
              taskId: taskId,
            ),
            transitionsBuilder: (_, animation, _, child) {
              final slide = Tween<Offset>(
                begin: const Offset(0, 0.08),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic));
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slide, child: child),
              );
            },
          ),
        )
        .whenComplete(() => _visible = false);
  }

  static void open(String? tone, String? taskId) {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    if (tone == 'payslip') {
      nav.push(MaterialPageRoute(builder: (_) => const PayslipListScreen()));
      return;
    }
    if (tone == 'task') {
      nav.push(MaterialPageRoute(builder: (_) => TaskPage(focusTaskId: taskId)));
      return;
    }
    nav.push(MaterialPageRoute(builder: (_) => const NotificationsPage()));
  }

  static String _text(String? primary, String? fallback, String empty) {
    final value = (primary != null && primary.isNotEmpty) ? primary : fallback;
    if (value == null || value.isEmpty) return empty;
    return value;
  }
}

class _ArrivalObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ArrivalAlert.flush();
    }
  }
}

enum _Tone {
  payslip,
  task,
  general;

  static _Tone from(String? raw) {
    switch (raw) {
      case 'payslip':
        return _Tone.payslip;
      case 'task':
        return _Tone.task;
      default:
        return _Tone.general;
    }
  }

  String get key {
    switch (this) {
      case _Tone.payslip:
        return 'payslip';
      case _Tone.task:
        return 'task';
      case _Tone.general:
        return 'general';
    }
  }

  int get notificationId {
    switch (this) {
      case _Tone.payslip:
        return 74001;
      case _Tone.task:
        return 74002;
      case _Tone.general:
        return 74003;
    }
  }

  String get label {
    switch (this) {
      case _Tone.payslip:
        return 'Salary slip';
      case _Tone.task:
        return 'Task';
      case _Tone.general:
        return 'Update';
    }
  }

  IconData get icon {
    switch (this) {
      case _Tone.payslip:
        return Icons.receipt_long_rounded;
      case _Tone.task:
        return Icons.task_alt_rounded;
      case _Tone.general:
        return Icons.notifications_active_rounded;
    }
  }

  Color get color {
    switch (this) {
      case _Tone.payslip:
        return AppColors.success;
      case _Tone.task:
        return AppColors.primary;
      case _Tone.general:
        return AppColors.warning;
    }
  }

  String get iosSound {
    switch (this) {
      case _Tone.payslip:
        return 'tone_payslip.wav';
      case _Tone.task:
        return 'tone_task.wav';
      case _Tone.general:
        return 'tone_general.wav';
    }
  }

  AndroidNotificationSound get androidSound {
    switch (this) {
      case _Tone.payslip:
        return const RawResourceAndroidNotificationSound('tone_payslip');
      case _Tone.task:
        return const RawResourceAndroidNotificationSound('tone_task');
      case _Tone.general:
        return const RawResourceAndroidNotificationSound('tone_general');
    }
  }

  Int64List get vibration {
    switch (this) {
      case _Tone.payslip:
        return Int64List.fromList([0, 180, 90, 180, 90, 360]);
      case _Tone.task:
        return Int64List.fromList([0, 120, 70, 120, 70, 120]);
      case _Tone.general:
        return Int64List.fromList([0, 280, 120, 280]);
    }
  }

  AndroidNotificationCategory get category {
    switch (this) {
      case _Tone.payslip:
        return AndroidNotificationCategory.event;
      case _Tone.task:
        return AndroidNotificationCategory.reminder;
      case _Tone.general:
        return AndroidNotificationCategory.message;
    }
  }

  AndroidNotificationChannel get channel {
    switch (this) {
      case _Tone.payslip:
        return AndroidNotificationChannel(
          'dashflow_tone_payslip',
          'Salary slips',
          description: 'Rings when a salary slip arrives',
          importance: Importance.max,
          playSound: true,
          sound: androidSound,
          enableVibration: true,
          vibrationPattern: vibration,
        );
      case _Tone.task:
        return AndroidNotificationChannel(
          'dashflow_tone_task',
          'Task updates',
          description: 'Rings when a task is assigned or updated',
          importance: Importance.max,
          playSound: true,
          sound: androidSound,
          enableVibration: true,
          vibrationPattern: vibration,
        );
      case _Tone.general:
        return AndroidNotificationChannel(
          'dashflow_tone_general',
          'Company updates',
          description: 'Rings for other company alerts',
          importance: Importance.max,
          playSound: true,
          sound: androidSound,
          enableVibration: true,
          vibrationPattern: vibration,
        );
    }
  }
}

class _ArrivalCard extends StatelessWidget {
  final _Tone tone;
  final String title;
  final String body;
  final String? taskId;

  const _ArrivalCard({
    required this.tone,
    required this.title,
    required this.body,
    this.taskId,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Material(
            color: AppColors.card,
            elevation: 12,
            shadowColor: const Color(0x331D1C19),
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: tone.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(tone.icon, color: tone.color, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tone.label,
                              style: TextStyle(
                                color: tone.color,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              style: const TextStyle(
                                color: AppColors.foreground,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (body.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      body,
                      style: const TextStyle(
                        color: AppColors.mutedForeground,
                        fontSize: 14.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Dismiss'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            ArrivalAlert.open(tone.key, taskId);
                          },
                          child: const Text('Open'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
