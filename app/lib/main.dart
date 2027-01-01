import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/app.dart';
import 'package:media_downloader_pro/core/app_info.dart';
import 'package:media_downloader_pro/core/startup_errors.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/startup_failure_screen.dart';

/// Startup never takes the app down with it.
///
/// Everything that happens before the first frame is wrapped: a failure is
/// recorded, and if it cannot be recovered the app opens a screen that shows
/// what went wrong instead of closing by itself. The Android side also leaves
/// a marker before the launch begins and clears it once the first frame
/// renders, so a death that never reaches Dart is still reported on the next
/// launch.
Future<void> main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        unawaited(recordStartupError('${details.exception}', details.stack));
      };
      // A failure inside the framework or a plugin must not end the app.
      PlatformDispatcher.instance.onError = (error, stack) {
        unawaited(recordStartupError('$error', stack));
        return true;
      };

      final appInfo = AppInfo();
      final crashedAt = await appInfo.previousLaunchCrashAt();
      if (crashedAt != null) {
        final log = await readLastStartupError();
        final when = crashedAt.toLocal().toString().split('.').first;
        runApp(
          StartupFailureScreen(
            details: [
              'The previous launch ended before the app drew its first screen.',
              'Last launch started at: $when',
              'That is a failure outside the app code, in the platform or in a',
              'plugin, and this screen is shown instead of closing again.',
              if (log != null) '',
              if (log != null) 'Recorded error:',
              if (log != null) log,
            ].join('\n'),
            onContinue: () {
              unawaited(appInfo.markStarted());
              unawaited(startApp());
            },
          ),
        );
        return;
      }

      await startApp();
    },
    (error, stack) {
      unawaited(recordStartupError('uncaught: $error', stack));
    },
  );
}

/// Normal startup: preferences, notifications, then the app.
Future<void> startApp() async {
  SharedPreferences? prefs;
  String? failure;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (e, s) {
    failure = 'SharedPreferences: $e';
    await recordStartupError(failure, s);
  }

  if (prefs == null) {
    runApp(
      StartupFailureScreen(
        details: failure,
        onContinue: () => unawaited(startApp()),
      ),
    );
    return;
  }

  // Notification plugin init (download progress notifications are posted by
  // the download engine in lib/data / lib/core; permission is requested in
  // context, not at startup).
  try {
    await FlutterLocalNotificationsPlugin().initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_launcher'),
      ),
    );
  } catch (e, s) {
    // Notifications are best-effort; never block startup on them.
    unawaited(recordStartupError('notifications: $e', s));
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MediaDownloaderProApp(),
    ),
  );

  // Reaching here means the app is up: the previous failure is history, and
  // the launch marker can be cleared.
  unawaited(clearStartupErrors());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(AppInfo().markStarted());
  });
}
