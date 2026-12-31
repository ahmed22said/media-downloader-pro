import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../repositories/download_repository_impl.dart';

/// WorkManager integration for resuming queued downloads in the background.
///
/// HONEST LIMITS (Android):
/// * WorkManager work is deferrable: the OS may delay it for battery/Doze
///   reasons, and a single work run is limited to roughly 10 minutes.
///   It is suitable for *resuming* queued/interrupted downloads, not as a
///   guarantee for multi-GB transfers.
/// * Long, user-visible downloads properly belong in a **foreground
///   service** (with a persistent notification). That needs AndroidManifest
///   service + `FOREGROUND_SERVICE`/`FOREGROUND_SERVICE_DATA_SYNC`
///   declarations and either native Kotlin or a plugin such as
///   flutter_foreground_task — neither is in the current dependency set,
///   so it is a TODO for the platform layer, not faked here.
/// * Requires WorkManager's Android setup (the plugin's default
///   initializer; no custom Kotlin needed for this basic usage).
const String resumeDownloadsTask = 'media_downloader_resume_downloads';
const String _oneOffUniqueName = 'resume-downloads-one-off';
const String _periodicUniqueName = 'resume-downloads-periodic';

/// Top-level entry point WorkManager calls in a background isolate.
/// Must stay top-level and keep the pragma annotation.
@pragma('vm:entry-point')
void downloadCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != resumeDownloadsTask) return true;
    try {
      final repository = DownloadRepositoryImpl();
      await repository.initForBackground();
      // Bounded by WorkManager's execution limit; anything unfinished
      // stays queued/paused on disk and a later run continues it.
      final idle = await repository.waitUntilIdle(
        timeout: const Duration(minutes: 9),
      );
      return idle;
    } catch (e) {
      debugPrint('Background download resume failed: $e');
      return false; // let WorkManager retry with backoff
    }
  });
}

bool _initialized = false;

Future<void> _ensureInitialized() async {
  if (_initialized) return;
  _initialized = true;
  await Workmanager().initialize(downloadCallbackDispatcher);
}

/// Ask WorkManager to resume queued downloads soon (e.g. after enqueue).
/// Failures (unsupported platform, missing plugin in tests) are swallowed:
/// foreground downloading still works without background scheduling.
Future<void> scheduleResumeDownloads() async {
  try {
    await _ensureInitialized();
    await Workmanager().registerOneOffTask(
      _oneOffUniqueName,
      resumeDownloadsTask,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  } catch (e) {
    debugPrint('Could not schedule background downloads: $e');
  }
}

/// Periodic safety net (minimum period on Android is 15 minutes) so queued
/// downloads eventually resume even if the app is not reopened.
Future<void> schedulePeriodicResumeDownloads() async {
  try {
    await _ensureInitialized();
    await Workmanager().registerPeriodicTask(
      _periodicUniqueName,
      resumeDownloadsTask,
      frequency: const Duration(minutes: 30),
      constraints: Constraints(networkType: NetworkType.connected),
    );
  } catch (e) {
    debugPrint('Could not schedule periodic background downloads: $e');
  }
}
