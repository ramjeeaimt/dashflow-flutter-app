import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dashflow/core/api/api_service.dart';

/// One ringing popup for every due task that is still not finished.
/// Android loops the alarm sound until the notification is opened or cancelled.
/// The backend sends it again if it is dismissed before the task is finished.
const taskAlarmChannelId = 'dashflow_task_alarms_v2';
const taskAlarmNotificationId = 73001;

/// Android Notification.FLAG_INSISTENT — repeat the sound until the user acts.
const _flagInsistent = 4;

const _clearedKey = 'task_alarm_cleared_at';
const _openKey = 'task_alarm_open';
const _openIdKey = 'task_alarm_open_id';

final FlutterLocalNotificationsPlugin taskAlarmPlugin =
    FlutterLocalNotificationsPlugin();

const _alarmSound = UriAndroidNotificationSound(
  'content://settings/system/alarm_alert',
);

const _channel = AndroidNotificationChannel(
  taskAlarmChannelId,
  'Task alarms',
  description: 'Rings until a due task is finished',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
  audioAttributesUsage: AudioAttributesUsage.alarm,
  sound: _alarmSound,
);

@pragma('vm:entry-point')
void taskAlarmNotificationTap(NotificationResponse response) {
  unawaited(TaskAlarm.onResponse(response));
}

class TaskAlarm {
  static bool _localReady = false;
  static bool _permissionsAsked = false;
  static DateTime? _lastRing;
  static AndroidScheduleMode scheduleMode =
      AndroidScheduleMode.inexactAllowWhileIdle;

  /// Set by the app shell so a tap can open the task list.
  static void Function(String? taskId)? openTasks;

  /// Taps on ordinary (non-alarm) notifications.
  static void Function()? onOtherTap;

  /// Taps on a salary-slip, task, or other arrival notification.
  static void Function(Map<String, dynamic> payload)? onArrivalTap;

  static bool openOnLaunch = false;
  static String? pendingTaskId;
  static bool navigationReady = false;

  /// Call once the home screen is on screen, so a tap that woke a killed app
  /// opens the task after splash instead of being replaced by it.
  static void markNavigationReady() {
    navigationReady = true;
    if (!openOnLaunch) return;
    openOnLaunch = false;
    final taskId = pendingTaskId;
    pendingTaskId = null;
    openTasks?.call(taskId);
  }

  static bool isAlarm(RemoteMessage message) =>
      message.data['kind'] == 'task-alarm';

  static void watchAppLifecycle() {
    WidgetsBinding.instance.addObserver(_ResumeObserver());
  }

  static Future<void> ensureLocal({bool requestPermissions = false}) async {
    if (_localReady && !requestPermissions) return;

    final init = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/launcher_icon'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
        notificationCategories: [
          DarwinNotificationCategory(
            'task_alarm_one',
            actions: [
              DarwinNotificationAction.plain('finish', 'Mark finished'),
              DarwinNotificationAction.plain(
                'open',
                'Open',
                options: {DarwinNotificationActionOption.foreground},
              ),
            ],
          ),
          DarwinNotificationCategory(
            'task_alarm',
            actions: [
              DarwinNotificationAction.plain(
                'open',
                'Open',
                options: {DarwinNotificationActionOption.foreground},
              ),
            ],
          ),
        ],
      ),
    );

    await taskAlarmPlugin.initialize(
      settings: init,
      onDidReceiveNotificationResponse: taskAlarmNotificationTap,
      onDidReceiveBackgroundNotificationResponse: taskAlarmNotificationTap,
    );

    if (!kIsWeb && Platform.isAndroid) {
      final android = taskAlarmPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.createNotificationChannel(_channel);
      if (requestPermissions && !_permissionsAsked) {
        _permissionsAsked = true;
        try {
          await android?.requestNotificationsPermission();
          await android?.requestFullScreenIntentPermission();
          final canExact = await android?.canScheduleExactNotifications();
          if (canExact != true) {
            await android?.requestExactAlarmsPermission();
          }
          if (await android?.canScheduleExactNotifications() == true) {
            scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
          }
        } catch (e) {
          debugPrint('Task alarm permission request failed: $e');
        }
      }
    }
    _localReady = true;
  }

  static Future<void> onRemote(RemoteMessage message) async {
    await ensureLocal();
    final data = message.data;
    final action = data['action'] ?? '';
    final sentAt = int.tryParse(data['sentAt'] ?? '') ?? 0;

    if (action == 'stop') {
      await _rememberCleared(sentAt);
      await cancel();
      return;
    }
    if (action != 'ring') return;

    final prefs = await SharedPreferences.getInstance();
    final auth = prefs.getString('token') ?? '';
    if (auth.isEmpty) {
      await cancel();
      return;
    }
    final mine = _userIdFrom(prefs.getString('user'));
    final target = data['userId']?.toString() ?? '';
    if (mine != null && target.isNotEmpty && mine != target) return;

    final cleared = prefs.getInt(_clearedKey) ?? 0;
    if (sentAt > 0 && sentAt <= cleared) return;

    // Show before any network call. A killed app only gets a few seconds in
    // this background isolate; waiting on the server would drop the popup.
    await _showFrom(null, data, force: true);

    Map<String, dynamic>? summary;
    try {
      summary = await ApiService.fetchTaskAlarm().timeout(
        const Duration(seconds: 8),
      );
    } catch (e) {
      debugPrint('Task alarm check failed: $e');
      return;
    }
    if (summary == null) return;
    if (summary['active'] != true) {
      final serverNow = int.tryParse('${summary['sentAt']}') ?? sentAt;
      await _rememberCleared(serverNow);
      await cancel();
      return;
    }
    await _showFrom(summary, data, force: true);
  }

  /// Asks the server what should be ringing. Cancels the popup when nothing
  /// is due anymore. [presentIfActive] restarts it after a status change.
  static Future<void> pull({bool presentIfActive = false}) async {
    Map<String, dynamic>? summary;
    try {
      summary = await ApiService.fetchTaskAlarm();
    } catch (e) {
      debugPrint('Task alarm sync failed: $e');
      return;
    }
    if (summary == null) return;
    if (summary['active'] == true) {
      if (presentIfActive) {
        await _showFrom(summary, const {}, force: true);
      }
      return;
    }
    final serverNow = int.tryParse('${summary['sentAt']}') ?? 0;
    await _rememberCleared(serverNow);
    await cancel();
  }

  static Future<void> onTaskStatusChanged() => pull(presentIfActive: true);

  static Future<void> onResume() async {
    await pull(presentIfActive: false);
    await _openIfRequested();
  }

  static Future<void> consumeLaunchRequest() => _openIfRequested();

  static Future<void> cancel() async {
    _lastRing = null;
    try {
      await ensureLocal();
      await taskAlarmPlugin.cancel(id: taskAlarmNotificationId);
    } catch (e) {
      debugPrint('Task alarm cancel failed: $e');
    }
  }

  static Future<void> onResponse(NotificationResponse response) async {
    if (response.notificationResponseType ==
        NotificationResponseType.notificationDismissed) {
      return;
    }
    final payload = _decode(response.payload);
    if (payload['kind'] == 'arrival') {
      onArrivalTap?.call(payload);
      return;
    }
    if (payload['kind'] != 'task-alarm') {
      onOtherTap?.call();
      return;
    }
    final taskId = payload['taskId']?.toString();
    final count = int.tryParse('${payload['count'] ?? 1}') ?? 1;

    if (response.actionId == 'finish' && taskId != null && taskId.isNotEmpty) {
      final ok = await _finish(taskId);
      if (ok) {
        // Stop this alarm even if the server cannot say what is due next.
        await cancel();
        await pull(presentIfActive: true);
        return;
      }
    }

    await _requestOpen(count <= 1 ? taskId : null);
  }

  static Future<void> _showFrom(
    Map<String, dynamic>? summary,
    Map<String, dynamic> data, {
    bool force = false,
  }) async {
    if (!force &&
        _lastRing != null &&
        DateTime.now().difference(_lastRing!) < const Duration(seconds: 45)) {
      return;
    }
    final title = (summary?['title'] ?? data['title'] ?? 'Task still open')
        .toString();
    final body =
        (summary?['body'] ??
                data['body'] ??
                'This keeps ringing until you mark it finished.')
            .toString();
    final taskId = (summary?['taskId'] ?? data['taskId'])?.toString();
    final count =
        int.tryParse('${summary?['count'] ?? data['count'] ?? 1}') ?? 1;
    final ids = _idList(summary?['taskIds'] ?? data['taskIds']);
    await _present(
      title: title,
      body: body,
      taskId: taskId,
      count: count,
      taskIds: ids,
    );
  }

  static Future<void> _present({
    required String title,
    required String body,
    required int count,
    String? taskId,
    List<String> taskIds = const [],
  }) async {
    await ensureLocal();
    _lastRing = DateTime.now();
    final payload = jsonEncode({
      'kind': 'task-alarm',
      'taskId': taskId,
      'taskIds': taskIds.join(','),
      'count': count,
    });
    final details = _details(body, count);
    await taskAlarmPlugin.show(
      id: taskAlarmNotificationId,
      title: title,
      body: body,
      notificationDetails: details,
      payload: payload,
    );
    try {
      await taskAlarmPlugin.periodicallyShow(
        id: taskAlarmNotificationId,
        title: title,
        body: body,
        repeatInterval: RepeatInterval.everyMinute,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Task alarm repeat was not scheduled: $e');
    }
  }

  static NotificationDetails _details(String body, int count) {
    final single = count <= 1;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        visibility: NotificationVisibility.public,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        playSound: true,
        sound: _alarmSound,
        enableVibration: true,
        vibrationPattern: Int64List.fromList([0, 800, 400, 800, 400, 800]),
        additionalFlags: Int32List.fromList([_flagInsistent]),
        icon: '@mipmap/launcher_icon',
        autoCancel: false,
        ongoing: false,
        onlyAlertOnce: false,
        ticker: 'Task still open',
        styleInformation: BigTextStyleInformation(body),
        actions: [
          if (single)
            const AndroidNotificationAction(
              'finish',
              'Mark finished',
              showsUserInterface: true,
              cancelNotification: false,
            ),
          const AndroidNotificationAction(
            'open',
            'Open',
            showsUserInterface: true,
            cancelNotification: false,
          ),
        ],
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: true,
        sound: 'tone_alarm.wav',
        interruptionLevel: InterruptionLevel.timeSensitive,
        categoryIdentifier: single ? 'task_alarm_one' : 'task_alarm',
      ),
    );
  }

  static Future<bool> _finish(String taskId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null || token.isEmpty) return false;
      final response = await http
          .put(
            Uri.parse('${ApiService.baseUrl}/projects/tasks/$taskId'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'status': 'done'}),
          )
          .timeout(const Duration(seconds: 12));
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Mark finished from alarm failed: $e');
      return false;
    }
  }

  static Future<void> _requestOpen(String? taskId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_openKey, true);
    if (taskId != null && taskId.isNotEmpty) {
      await prefs.setString(_openIdKey, taskId);
    } else {
      await prefs.remove(_openIdKey);
    }
    await _openIfRequested();
  }

  static Future<void> _openIfRequested() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // the tap may have been saved by another isolate
    if (prefs.getBool(_openKey) != true) return;
    final taskId = prefs.getString(_openIdKey);
    await prefs.remove(_openKey);
    await prefs.remove(_openIdKey);
    if (!navigationReady || openTasks == null) {
      openOnLaunch = true;
      pendingTaskId = taskId;
      return;
    }
    openTasks!(taskId);
  }

  static Future<void> _rememberCleared(int sentAt) async {
    if (sentAt <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_clearedKey) ?? 0;
    if (sentAt > current) await prefs.setInt(_clearedKey, sentAt);
  }

  static String? _userIdFrom(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final user = jsonDecode(raw);
      if (user is Map) return user['id']?.toString();
    } catch (_) {}
    return null;
  }

  static Map<String, dynamic> _decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {};
  }

  static List<String> _idList(dynamic raw) {
    if (raw is List) {
      return raw
          .map((item) => item.toString())
          .where((id) => id.isNotEmpty)
          .toList();
    }
    return raw
            ?.toString()
            .split(',')
            .map((id) => id.trim())
            .where((id) => id.isNotEmpty)
            .toList() ??
        const [];
  }
}

class _ResumeObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(TaskAlarm.onResume());
    }
  }
}
