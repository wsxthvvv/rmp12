import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static const String _channelId = 'reminders_channel_v2';
  static const String _channelName = 'Напоминания';
  static const String _channelDesc = 'Локальные напоминания';

  static Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    final tzName = await FlutterTimezone.getLocalTimezone();
    try {
      tz.setLocalLocation(tz.getLocation(tzName));
    } catch (e, st) {
      debugPrint('Timezone "$tzName" не найден в IANA, планирование через UTC: $e');
      debugPrint('$st');
      tz.setLocalLocation(tz.UTC);
    }

    const android = AndroidInitializationSettings('@drawable/ic_notification');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(
      settings,
      onDidReceiveNotificationResponse: _onTap,
    );

    if (Platform.isAndroid) {
      await _android?.createNotificationChannel(
        const AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
    }

    _initialized = true;
  }

  static void _onTap(NotificationResponse details) {
    debugPrint('Notification tapped: ${details.payload}');
  }

  static Future<bool> requestAndroidPermissions() async {
    if (!Platform.isAndroid) return true;
    await _android?.requestNotificationsPermission();
    await _android?.requestExactAlarmsPermission();
    final enabled = await _android?.areNotificationsEnabled() ?? false;
    return enabled;
  }

  static Future<bool> areNotificationsEnabled() async {
    if (!Platform.isAndroid) return true;
    return await _android?.areNotificationsEnabled() ?? true;
  }

  static Future<AndroidScheduleMode> _pickScheduleMode() async {
    if (!Platform.isAndroid) return AndroidScheduleMode.alarmClock;
    final canExact = await _android?.canScheduleExactNotifications();
    if (canExact == true) {
      return AndroidScheduleMode.alarmClock;
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static bool _canRetryExact(AndroidScheduleMode mode) =>
      mode == AndroidScheduleMode.exactAllowWhileIdle ||
      mode == AndroidScheduleMode.alarmClock ||
      mode == AndroidScheduleMode.exact;

  static tz.TZDateTime _instantAsUtcTz(DateTime localWallClock) {
    return tz.TZDateTime.fromMillisecondsSinceEpoch(
      tz.UTC,
      localWallClock.millisecondsSinceEpoch,
    );
  }

  static AndroidNotificationDetails _androidDetails({
    required String title,
    required String body,
  }) {
    return AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      ticker: title,
      icon: 'ic_notification',
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.event,
      styleInformation: body.trim().isEmpty
          ? null
          : BigTextStyleInformation(
              body,
              contentTitle: title,
            ),
    );
  }

  static Future<void> scheduleReminder(Reminder r) async {
    if (!Platform.isAndroid) return;
    if (!r.scheduledAt.isAfter(DateTime.now())) return;

    final body = r.description.trim().isEmpty ? ' ' : r.description;

    final androidDetails = _androidDetails(title: r.title, body: body);

    final details = NotificationDetails(android: androidDetails);
    final when = _instantAsUtcTz(r.scheduledAt);

    var mode = await _pickScheduleMode();
    try {
      await _plugin.zonedSchedule(
        r.id,
        r.title,
        body,
        when,
        details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: '${r.id}',
      );
    } on Object catch (e, st) {
      if (_canRetryExact(mode)) {
        debugPrint('scheduleReminder exact/alarmClock failed, retry inexact: $e');
        debugPrint('$st');
        mode = AndroidScheduleMode.inexactAllowWhileIdle;
        await _plugin.zonedSchedule(
          r.id,
          r.title,
          body,
          when,
          details,
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: '${r.id}',
        );
      } else {
        rethrow;
      }
    }
  }

  static Future<void> rescheduleFutureReminders(Iterable<Reminder> reminders) async {
    if (!Platform.isAndroid) return;
    for (final r in reminders) {
      if (!r.scheduledAt.isAfter(DateTime.now())) continue;
      try {
        await scheduleReminder(r);
      } catch (e, st) {
        debugPrint('reschedule id=${r.id}: $e\n$st');
      }
    }
  }

  static Future<void> cancel(int notificationId) async {
    await _plugin.cancel(notificationId);
  }
}
