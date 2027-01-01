import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'ytdlp_engine.dart';

/// Outcome of one "make sure the engine is current" pass.
class EngineUpdateResult {
  const EngineUpdateResult({
    required this.status,
    this.version,
    this.fromCache = false,
  });

  /// `DONE`, `ALREADY_UP_TO_DATE`, `ERROR` (the check ran and failed) or
  /// `SKIPPED` (checked recently enough, nothing was asked of the engine).
  final String status;

  /// yt-dlp version to run after this pass, when known.
  final String? version;

  /// True when the result comes from the stored state, not a live check.
  final bool fromCache;

  bool get failed => status == 'ERROR';

  /// One short line for an error message, e.g. `yt-dlp 2026.12.12`.
  String get label => version == null ? 'yt-dlp' : 'yt-dlp $version';
}

/// Keeps the bundled yt-dlp current.
///
/// The app ships youtubedl-android with a pinned yt-dlp, and the platforms it
/// downloads from (YouTube above all) change far faster than that pin. yt-dlp
/// itself is the fix for those changes, so the engine is refreshed from
/// inside the app: once per [maxAge], and once more after a failure sooner
/// ([retryAfterFailure]) so a bad network moment does not leave the app on a
/// stale engine for a day.
///
/// [ensureFresh] never throws: an engine that cannot be updated is reported,
/// not turned into a failed download.
class EngineUpdater {
  EngineUpdater({
    YtDlpEngine? engine,
    this.maxAge = const Duration(hours: 24),
    this.retryAfterFailure = const Duration(hours: 1),
    this.timeout = const Duration(seconds: 120),
  }) : _engine = engine ?? YtDlpEngine();

  final YtDlpEngine _engine;
  final Duration maxAge;
  final Duration retryAfterFailure;

  /// A hung update must not hold a download hostage.
  final Duration timeout;

  static const String _keyAttemptAt = 'engine_update_attempt_at_ms';
  static const String _keySucceeded = 'engine_update_succeeded';
  static const String _keyVersion = 'engine_version';

  Future<EngineUpdateResult>? _inFlight;

  /// Runs at most one update at a time; concurrent callers share the result.
  Future<EngineUpdateResult> ensureFresh() {
    return _inFlight ??= _run().whenComplete(() => _inFlight = null);
  }

  Future<EngineUpdateResult> _run() async {
    final prefs = await _prefs();
    final now = DateTime.now();
    final lastVersion = _read<String>(prefs, _keyVersion);
    final lastSucceeded = _read<bool>(prefs, _keySucceeded) ?? false;
    final lastAttemptAt = _read<int>(prefs, _keyAttemptAt);

    if (lastAttemptAt != null) {
      final age = now.difference(
        DateTime.fromMillisecondsSinceEpoch(lastAttemptAt),
      );
      final window = lastSucceeded ? maxAge : retryAfterFailure;
      if (age >= Duration.zero && age < window) {
        return EngineUpdateResult(
          status: 'SKIPPED',
          version: lastVersion,
          fromCache: true,
        );
      }
    }

    var status = 'ERROR';
    String? version = lastVersion;
    try {
      status = await _engine.update().timeout(timeout);
      version = await _engine.version() ?? version;
    } catch (_) {
      // Offline, GitHub unreachable, or the update ran past its timeout: the
      // download still goes ahead on whatever engine is installed.
      status = 'ERROR';
    }

    final succeeded = status == 'DONE' || status == 'ALREADY_UP_TO_DATE';
    await _write(prefs, _keyAttemptAt, now.millisecondsSinceEpoch);
    await _write(prefs, _keySucceeded, succeeded);
    if (version != null) await _write(prefs, _keyVersion, version);

    return EngineUpdateResult(status: status, version: version);
  }

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      // No plugin (unit tests) or unreadable store: run without caching.
      return null;
    }
  }

  T? _read<T>(SharedPreferences? prefs, String key) {
    if (prefs == null) return null;
    try {
      return prefs.get(key) as T?;
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(SharedPreferences? prefs, String key, Object value) async {
    if (prefs == null) return;
    try {
      if (value is int) await prefs.setInt(key, value);
      if (value is bool) await prefs.setBool(key, value);
      if (value is String) await prefs.setString(key, value);
    } catch (_) {
      // Caching is best effort.
    }
  }
}
