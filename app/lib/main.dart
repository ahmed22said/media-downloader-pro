import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:media_downloader_pro/app.dart';
import 'package:media_downloader_pro/presentation/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();

  // Notification plugin init (download progress notifications are posted by
  // the download engine in lib/data / lib/core; permission is requested in
  // context, not at startup).
  try {
    await FlutterLocalNotificationsPlugin().initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_launcher'),
      ),
    );
  } catch (_) {
    // Notifications are best-effort; never block startup on them.
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const MediaDownloaderProApp(),
    ),
  );
}
