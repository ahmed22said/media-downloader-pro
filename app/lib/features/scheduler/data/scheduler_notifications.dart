import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/scheduler_entities.dart';

/// Local reminder notifications for due posts.
///
/// Publishing itself is manual (share sheet) until official API
/// connections exist, so the notification says "time to publish",
/// never "posted".
///
/// API note: pubspec pins flutter_local_notifications ^18.0.1, whose
/// API is positional (`initialize(settings)`, `zonedSchedule(id, ...)`,
/// `cancel(id)`). If the pin moves to >= 19, convert to named params
/// (download_notifications.dart uses the same positional form).
///
/// Android requirements for the coordinator/platform owner:
/// POST_NOTIFICATIONS permission, and for reminders to survive reboot
/// the plugin's ScheduledNotificationReceiver /
/// ScheduledNotificationBootReceiver entries in AndroidManifest.xml.
/// Inexact scheduling is used deliberately so no exact-alarm
/// permission is needed; delivery may drift by a few minutes.
abstract interface class SchedulerNotifier {
  Future<void> scheduleReminder(ScheduledPost post,
      {required String title, required String body});
  Future<void> cancelReminder(ScheduledPost post);
}

class NoopSchedulerNotifier implements SchedulerNotifier {
  const NoopSchedulerNotifier();
  @override
  Future<void> scheduleReminder(ScheduledPost post,
      {required String title, required String body}) async {}
  @override
  Future<void> cancelReminder(ScheduledPost post) async {}
}

class LocalSchedulerNotifier implements SchedulerNotifier {
  LocalSchedulerNotifier([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  static const _channelId = 'scheduler_reminders';
  static const _channelName = 'Post reminders';

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true; // set first: never retry-storm on failure
    try {
      tz_data.initializeTimeZones();
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_launcher'),
        ),
      );
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Scheduler notifications unavailable: $e');
    }
  }

  // Offset from download ids to avoid collisions in the same app.
  int _idFor(ScheduledPost post) =>
      0x40000000 | (post.id.hashCode & 0x3fffffff);

  @override
  Future<void> scheduleReminder(ScheduledPost post,
      {required String title, required String body}) async {
    final at = post.scheduledAt;
    if (at == null || !at.isAfter(DateTime.now())) return;
    await _ensureInitialized();
    try {
      await _plugin.zonedSchedule(
        _idFor(post),
        title,
        body,
        // TZDateTime.from preserves the instant regardless of the
        // location used, so no device-timezone lookup is needed.
        tz.TZDateTime.from(at, tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: 'Reminders when a scheduled post is due',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: post.id,
      );
    } catch (e) {
      debugPrint('Could not schedule post reminder: $e');
    }
  }

  @override
  Future<void> cancelReminder(ScheduledPost post) async {
    try {
      await _plugin.cancel(_idFor(post));
    } catch (_) {}
  }
}
