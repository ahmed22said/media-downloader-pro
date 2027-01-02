import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/download_task.dart';
import '../../domain/entities/media_info.dart';
import '../../domain/repositories/download_repository.dart';
import '../download/background_tasks.dart';
import '../download/download_engine.dart';
import '../download/download_settings.dart';

/// [DownloadRepository] backed by [DownloadEngine].
///
/// Usage from the app layer:
/// ```dart
/// final downloads = DownloadRepositoryImpl();
/// await downloads.init();
/// ```
/// Settings (max concurrent, Wi-Fi-only, size limit) persist in
/// shared_preferences; tasks/history/favourites persist as JSON in app
/// documents via the engine's task store.
class DownloadRepositoryImpl implements DownloadRepository {
  DownloadRepositoryImpl({DownloadEngine? engine})
    : _engine = engine ?? DownloadEngine();

  final DownloadEngine _engine;
  bool _initialized = false;

  static const String _settingsKey = 'download_settings_v1';

  DownloadSettings get settings => _engine.settings;
  List<DownloadTask> get currentTasks => _engine.tasks;

  /// Loads persisted settings + tasks, restores interrupted downloads as
  /// paused, resumes the queue, and registers the periodic WorkManager
  /// safety net. Safe to call more than once.
  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await _loadSettings();
    await _engine.init();
    // Refresh the engine a few seconds after the app is up, in the background
    // and only when nothing is downloading. Nothing awaits it, so a slow or
    // broken update can never hold up startup or a download.
    unawaited(
      _engine.refreshEngineWhenIdle(delay: const Duration(seconds: 8)),
    );
    await schedulePeriodicResumeDownloads();
  }

  /// Like [init] but without registering WorkManager work (used inside the
  /// WorkManager background isolate itself).
  Future<void> initForBackground() async {
    if (_initialized) return;
    _initialized = true;
    await _loadSettings();
    // No engine refresh here: a background isolate has no live platform
    // channel for the yt-dlp engine, and the foreground app already keeps it
    // current.
    await _engine.init();
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          await _engine.updateSettings(DownloadSettings.fromJson(decoded));
        }
      }
    } catch (_) {
      // Corrupt/unavailable preferences: fall back to defaults rather
      // than blocking downloads entirely.
    }
  }

  /// Persists and applies new settings (settings screen entry point).
  Future<void> updateSettings(DownloadSettings settings) async {
    await _engine.updateSettings(settings);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
    } catch (_) {}
  }

  Future<bool> waitUntilIdle({Duration timeout = const Duration(minutes: 9)}) =>
      _engine.waitUntilIdle(timeout: timeout);

  @override
  Stream<List<DownloadTask>> watchTasks() => _engine.watchTasks();

  @override
  Future<void> enqueue(
    MediaInfo info,
    MediaFormat format, {
    bool allowMetered = false,
  }) async {
    await init();
    await _engine.enqueue(info, format, allowMetered: allowMetered);
    await scheduleResumeDownloads();
  }

  @override
  Future<void> pause(String id) => _engine.pause(id);

  @override
  Future<void> resume(String id) async {
    await _engine.resume(id);
    await scheduleResumeDownloads();
  }

  @override
  Future<void> cancel(String id) => _engine.cancel(id);

  @override
  Future<void> retry(String id) async {
    await _engine.retry(id);
    await scheduleResumeDownloads();
  }

  @override
  Future<void> delete(String id, {bool deleteFile = false}) =>
      _engine.delete(id, deleteFile: deleteFile);

  @override
  Future<void> toggleFavorite(String id) => _engine.toggleFavorite(id);
}
