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
