import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/app.dart';
import 'package:media_downloader_pro/core/startup_errors.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/screens/startup_failure_screen.dart';

/// Startup never takes the app down with it.
///
/// Everything that has to happen before the first frame is wrapped: a failure
/// is recorded, and if it cannot be recovered the app opens a screen that
/// shows what went wrong instead of closing by itself.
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

      SharedPreferences? prefs;
      String? failure;
      try {
        prefs = await SharedPreferences.getInstance();
      } catch (e, s) {
        failure = 'SharedPreferences: $e';
        await recordStartupError(failure, s);
      }

      if (prefs == null) {
        runApp(StartupFailureScreen(details: failure));
        return;
      }

      // Notification plugin init (download progress notifications are posted
      // by the download engine in lib/data / lib/core; permission is requested
      // in context, not at startup).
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

      // Reaching here means the app is up: the previous failure is history.
      unawaited(clearStartupErrors());
    },
    (error, stack) {
      unawaited(recordStartupError('uncaught: $error', stack));
    },
  );
}
