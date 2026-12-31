import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/utils/format_utils.dart';
import '../../domain/entities/download_task.dart';

/// Download notifications. Abstracted so the engine is unit-testable and
/// so notification failures can never break a download.
abstract interface class DownloadNotifier {
  Future<void> showProgress(DownloadTask task);
  Future<void> showCompleted(DownloadTask task);
  Future<void> showFailed(DownloadTask task);
  Future<void> cancel(DownloadTask task);
}

class NoopDownloadNotifier implements DownloadNotifier {
  const NoopDownloadNotifier();
  @override
  Future<void> showProgress(DownloadTask task) async {}
  @override
  Future<void> showCompleted(DownloadTask task) async {}
  @override
  Future<void> showFailed(DownloadTask task) async {}
  @override
  Future<void> cancel(DownloadTask task) async {}
}

/// Real notifications via flutter_local_notifications.
///
/// Uses the flutter_local_notifications ^18 positional API
/// (`initialize(settings)`, `show(id, title, body, details)`, `cancel(id)`),
/// matching the pubspec pin and the scheduler module.
///
/// Requires the Android side (owned by the platform agent):
/// * `@drawable/ic_launcher` icon (default Flutter template has it),
/// * `POST_NOTIFICATIONS` permission on Android 13+ (requested here via the
///   plugin; also declare it in AndroidManifest),
/// * optionally a foreground-service declaration if downloads are later
///   moved into a foreground service (see background_tasks.dart).
class LocalDownloadNotifier implements DownloadNotifier {
  LocalDownloadNotifier([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  final Map<String, DateTime> _lastProgressAt = {};
  final Map<String, int> _lastProgressPercent = {};

  static const String _channelId = 'downloads';
  static const String _channelName = 'Downloads';

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    _initialized = true; // set first: never retry-storm on failure
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_launcher'),
        ),
      );
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('Download notifications unavailable: $e');
    }
  }

  // Stable across restarts (String.hashCode is not), positive, and small
  // enough for Android notification ids.
  int _idFor(DownloadTask task) =>
      int.parse(FormatUtils.stableHash(task.id), radix: 16) & 0x3fffffff;

  AndroidNotificationDetails _details({
    bool ongoing = false,
    bool showProgress = false,
    int progress = 0,
  }) {
    return AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Download progress and completion',
      importance: ongoing ? Importance.low : Importance.defaultImportance,
      priority: ongoing ? Priority.low : Priority.defaultPriority,
      ongoing: ongoing,
      autoCancel: !ongoing,
      onlyAlertOnce: true,
      showProgress: showProgress,
      maxProgress: 100,
      progress: progress,
    );
  }

  @override
  Future<void> showProgress(DownloadTask task) async {
    // Throttle: at most one update per second, and only on % change
    // (or every 5s when total size is unknown).
    final now = DateTime.now();
    final percent = (task.progress * 100).floor();
    final lastAt = _lastProgressAt[task.id];
    final lastPercent = _lastProgressPercent[task.id];
    if (lastAt != null &&
        now.difference(lastAt) < const Duration(seconds: 1) &&
        percent == lastPercent) {
      return;
    }
    _lastProgressAt[task.id] = now;
    _lastProgressPercent[task.id] = percent;
    await _ensureInitialized();
    try {
      final total = task.totalBytes;
      final body = total != null
          ? '$percent% • ${FormatUtils.formatBytes(task.downloadedBytes)} of '
              '${FormatUtils.formatBytes(total)} • '
              '${FormatUtils.formatSpeed(task.speedBytesPerSec)}'
          : '${FormatUtils.formatBytes(task.downloadedBytes)} • '
              '${FormatUtils.formatSpeed(task.speedBytesPerSec)}';
      await _plugin.show(_idFor(task), 'Downloading ${task.title}', body, NotificationDetails(
          android: _details(
            ongoing: true,
            showProgress: total != null,
            progress: percent,
          ),
        ),
      );
    } catch (_) {
      // Notifications must never break downloads.
    }
  }

  @override
  Future<void> showCompleted(DownloadTask task) async {
    _lastProgressAt.remove(task.id);
    _lastProgressPercent.remove(task.id);
    await _ensureInitialized();
    try {
      await _plugin.show(_idFor(task), 'Download complete', task.title, NotificationDetails(android: _details()),
      );
    } catch (_) {}
  }

  @override
  Future<void> showFailed(DownloadTask task) async {
    _lastProgressAt.remove(task.id);
    _lastProgressPercent.remove(task.id);
    await _ensureInitialized();
    try {
      await _plugin.show(_idFor(task), 'Download failed', task.errorMessage ?? task.title, NotificationDetails(android: _details()),
      );
    } catch (_) {}
  }

  @override
  Future<void> cancel(DownloadTask task) async {
    _lastProgressAt.remove(task.id);
    _lastProgressPercent.remove(task.id);
    try {
      await _plugin.cancel(_idFor(task));
    } catch (_) {}
  }
}
