import 'dart:async';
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
import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:dashflow/features/payslip/pages/payslip_list_screen.dart';
import 'package:dashflow/features/task/new_task_alert_screen.dart';
import 'package:dashflow/features/task/task_page.dart';
import 'package:dashflow/main.dart';

const _pendingKey = 'arrival_pending';

/// Android's Notification.FLAG_INSISTENT: repeat the sound until the user acts.
const _flagInsistent = 4;

const _newTaskNotificationId = 73011;
final _newTaskVibration = Int64List.fromList([0, 800, 400, 800, 400, 800]);
final _newTaskChannel = AndroidNotificationChannel(
  'dashflow_task_assign_alarm_v2',
  'New task alarm',
  description: 'Keeps ringing when a new task is assigned to you',
  importance: Importance.max,
  playSound: true,
  sound: _Tone.task.androidSound,
  enableVibration: true,
  vibrationPattern: _newTaskVibration,
  audioAttributesUsage: AudioAttributesUsage.alarm,
);

/// A one-time "you received something" alert. Salary slips, new tasks, and
/// other updates each use their own sound, their own vibration, and a card
/// drawn on top of the screen.
class ArrivalAlert {
  static bool _visible = false;
  static _ArrivalObserver? _observer;

  /// Rings for as long as the new-task screen is open. Android only.
  static const _native = MethodChannel('dashflow/task_alert');

  // The same new task can arrive twice: as a push and as a notification tap.
  static String? _lastTaskId;
  static DateTime? _lastTaskAt;

  /// A task that was just assigned to this person rings like a call. The server
  /// sends comments and due reminders with the same type; comments have their
  /// own title and reminders have their own [kind].
  @visibleForTesting
  static bool isNewTask(Map<String, dynamic> data, String title) =>
      data['tone'] == 'task' &&
      '${data['type']}'.toUpperCase() == 'TASK_ASSIGNED' &&
      '${data['taskId'] ?? ''}'.isNotEmpty &&
      title == 'New task assigned';

  /// The server confirms one's own check-in and check-out with a push. The app has
  /// already said so on the spot, so this must not open anything on top of the
  /// home page. It stays in the list of notifications.
  @visibleForTesting
  static bool isOwnAttendance(Map<String, dynamic> data, String title) =>
      '${data['type']}'.toLowerCase() == 'attendance' &&
      const {
        'Check-In Successful',
        'Late Check-in',
        'Early Check-in',
        'Check-Out Successful',
      }.contains(title);

  static bool get _onAndroid => !kIsWeb && Platform.isAndroid;

  static Future<void> _startRinging() async {
    if (!_onAndroid) return;
    try {
      final ringing = await _native.invokeMethod<bool>('startRinging');
      // The notification rings too, and only one of them should.
      if (ringing == true) await _cancelNewTaskNotification();
    } catch (e) {
      debugPrint('Could not ring: $e');
    }
  }

  static Future<void> _stopRinging() async {
    await _cancelNewTaskNotification();
    if (!_onAndroid) return;
    try {
      await _native.invokeMethod('stopRinging');
    } catch (e) {
      debugPrint('Could not stop ringing: $e');
    }
  }

  static Future<void> _cancelNewTaskNotification() async {
    try {
      await taskAlarmPlugin.cancel(id: _newTaskNotificationId);
    } catch (e) {
      debugPrint('Could not remove the new task notification: $e');
    }
  }

  /// Android: picks up a new-task alert that native code opened the app with.
  static Future<void> listenNative() async {
    if (!_onAndroid) return;
    _native.setMethodCallHandler((call) async {
      if (call.method == 'alert' && call.arguments is Map) {
        presentFromPayload(Map<String, dynamic>.from(call.arguments as Map));
      }
    });
    try {
      final launch = await _native.invokeMethod<Map>('takeLaunchAlert');
      if (launch != null) presentFromPayload(Map<String, dynamic>.from(launch));
    } catch (e) {
      debugPrint('No native task alert: $e');
    }
  }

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
    await android?.createNotificationChannel(_newTaskChannel);
  }

  static Future<void> onRemote(RemoteMessage message) async {
    final title = _text(
      message.data['title'],
      message.notification?.title,
      'New update',
    );
    if (isOwnAttendance(message.data, title)) return;
    final body = _text(message.data['body'], message.notification?.body, '');
    final tone = _Tone.from(message.data['tone']);
    final taskId = message.data['taskId'];
    final newTask = isNewTask(message.data, title);

    final resumed =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    // iOS already rings from the push itself while the app is closed.
    // Android needs us to post the notification, because the push is data-only
    // so this process can choose the sound and the vibration.
    final iosAlreadyRang =
        Platform.isIOS && message.notification != null && !resumed;
    if (!iosAlreadyRang) {
      await _ring(tone, title, body, taskId, newTask);
    }
    await _remember(tone, title, body, taskId, newTask);
    await flush();
  }

  /// Shows a card that was received while the app was closed or still on splash.
  static Future<void> flush() async {
    if (!TaskAlarm.navigationReady ||
        navigatorKey.currentState == null ||
        _visible) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    // The background isolate writes this while the app is closed.
    await prefs.reload();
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
    // Seen much later it is not a call any more, just a card.
    final at = data['at'];
    final fresh =
        at is int &&
        DateTime.now().millisecondsSinceEpoch - at <
            const Duration(minutes: 10).inMilliseconds;
    if (data['call'] == true && !fresh) await _cancelNewTaskNotification();
    _showCard(
      tone: _Tone.from(data['tone']?.toString()),
      title: data['title']?.toString() ?? 'New update',
      body: data['body']?.toString() ?? '',
      taskId: data['taskId']?.toString(),
      newTask: data['call'] == true && fresh,
    );
  }

  /// A notification tap. The sound already played; this puts the card on screen.
  static void presentFromPayload(Map<String, dynamic> payload) {
    final tone = _Tone.from(payload['tone']?.toString());
    final title = payload['title']?.toString() ?? 'New update';
    if (isOwnAttendance(payload, title)) return;
    final body = payload['body']?.toString() ?? '';
    final taskId = payload['taskId']?.toString();
    final newTask = '${payload['call']}' == 'true' || isNewTask(payload, title);
    if (!TaskAlarm.navigationReady || navigatorKey.currentState == null) {
      _remember(tone, title, body, taskId, newTask);
      return;
    }
    // Shown now, so the saved copy must not come up a second time.
    SharedPreferences.getInstance().then((prefs) => prefs.remove(_pendingKey));
    _showCard(
      tone: tone,
      title: title,
      body: body,
      taskId: taskId,
      newTask: newTask,
    );
  }

  /// Cold start from a notification tap, before the first frame.
  static Future<void> captureLaunch() async {
    final launch = await taskAlarmPlugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return;
    final response = launch?.notificationResponse;
    if (response == null) return;
    // Same handling as a tap while the app is running: arrival cards, task
    // alarms (including "Mark finished") and everything else. Not awaited,
    // because finishing a task talks to the server.
    unawaited(TaskAlarm.onResponse(response));
  }

  static Future<void> _ring(
    _Tone tone,
    String title,
    String body,
    String? taskId,
    bool newTask,
  ) async {
    await ensureChannels();
    HapticFeedback.heavyImpact();
    final channel = newTask ? _newTaskChannel : tone.channel;
    await taskAlarmPlugin.show(
      id: newTask ? _newTaskNotificationId : tone.notificationId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.max,
          priority: Priority.max,
          category: newTask ? AndroidNotificationCategory.call : tone.category,
          fullScreenIntent: true,
          additionalFlags: newTask
              ? Int32List.fromList([_flagInsistent])
              : null,
          ongoing: newTask,
          audioAttributesUsage: newTask
              ? AudioAttributesUsage.alarm
              : AudioAttributesUsage.notification,
          visibility: NotificationVisibility.public,
          playSound: true,
          sound: tone.androidSound,
          enableVibration: true,
          vibrationPattern: channel.vibrationPattern,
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
        if (newTask) 'call': true,
      }),
    );
  }

  static Future<void> _remember(
    _Tone tone,
    String title,
    String body,
    String? taskId,
    bool newTask,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pendingKey,
      jsonEncode({
        'tone': tone.key,
        'title': title,
        'body': body,
        'taskId': taskId,
        'call': newTask,
        'at': DateTime.now().millisecondsSinceEpoch,
      }),
    );
  }

  static void _showCard({
    required _Tone tone,
    required String title,
    required String body,
    String? taskId,
    bool newTask = false,
  }) {
    final nav = navigatorKey.currentState;
    if (nav == null || _visible) return;
    if (newTask && taskId != null) {
      final last = _lastTaskAt;
      if (_lastTaskId == taskId &&
          last != null &&
          DateTime.now().difference(last) < const Duration(minutes: 2)) {
        _stopRinging();
        return;
      }
      _lastTaskId = taskId;
      _lastTaskAt = DateTime.now();
      _visible = true;
      _startRinging();
      nav
          .push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => NewTaskAlertScreen(
                title: title,
                body: body,
                onOpen: () => open('task', taskId),
              ),
            ),
          )
          .whenComplete(() {
            _visible = false;
            _stopRinging();
          });
      return;
    }
    _visible = true;
    HapticFeedback.mediumImpact();
    nav
        .push(
          PageRouteBuilder(
            opaque: false,
            barrierDismissible: true,
            barrierColor: AppColors.scrim,
            transitionDuration: const Duration(milliseconds: 280),
            pageBuilder: (_, _, _) => _ArrivalCard(
              tone: tone,
              title: title,
              body: body,
              taskId: taskId,
            ),
            transitionsBuilder: (_, animation, _, child) {
              final slide =
                  Tween<Offset>(
                    begin: const Offset(0, 0.08),
                    end: Offset.zero,
                  ).animate(
                    CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    ),
                  );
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
      nav.push(
        MaterialPageRoute(builder: (_) => TaskPage(focusTaskId: taskId)),
      );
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
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
          child: Material(
            color: AppColors.card,
            borderRadius: AppRadius.xl,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconTile(
                        tone.icon,
                        color: tone.color,
                        size: AppSize.control,
                      ),
                      Gap.m,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tone.label,
                              style: AppText.label.tint(tone.color),
                            ),
                            Text(title, style: AppText.title),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (body.isNotEmpty) ...[
                    Gap.l,
                    Text(
                      body,
                      style: AppText.body.tint(AppColors.mutedForeground),
                    ),
                  ],
                  Gap.xl,
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          'Dismiss',
                          kind: AppButtonKind.outline,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      Gap.m,
                      Expanded(
                        child: AppButton(
                          'Open',
                          onPressed: () {
                            Navigator.of(context).pop();
                            ArrivalAlert.open(tone.key, taskId);
                          },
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
