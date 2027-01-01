import 'package:flutter/services.dart';

/// Reads the version the platform actually installed.
///
/// Answered by the Android side from the package manager, so the About screen
/// cannot drift from what was built, and so no extra plugin has to be loaded
/// during app startup.
class AppInfo {
  AppInfo({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('com.mediadownloader.pro/app');

  final MethodChannel _channel;

  /// When the previous launch died before the first frame, the moment it
  /// started; null when the last launch finished starting.
  Future<DateTime?> previousLaunchCrashAt() async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>('launchState');
      final raw = map?['previousCrashAt'];
      final ms = raw is int ? raw : int.tryParse('${raw ?? ''}');
      if (ms == null || ms <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  /// Clears the launch marker: the app reached its first frame.
  Future<void> markStarted() async {
    try {
      await _channel.invokeMethod<bool>('markStarted');
    } catch (_) {
      // Best effort; the next launch simply reports again.
    }
  }

  /// `1.0.0 (1)`, or null when the platform cannot answer.
  Future<String?> versionLabel() async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>('version');
      final version = map?['version']?.toString().trim();
      final build = map?['build']?.toString().trim();
      if (version == null || version.isEmpty) return null;
      if (build == null || build.isEmpty) return version;
      return '$version ($build)';
    } catch (_) {
      return null;
    }
  }
}
