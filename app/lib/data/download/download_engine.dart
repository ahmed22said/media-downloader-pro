import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/file_name_sanitizer.dart';
import '../../core/utils/format_utils.dart';
import '../../core/utils/url_validator.dart';
import '../../domain/entities/download_task.dart';
import '../../domain/entities/media_info.dart';
import 'connectivity_checker.dart';
import 'download_notifications.dart';
import 'download_settings.dart';
import 'download_task_store.dart';
import 'engine_updater.dart';
import 'ytdlp_engine.dart';

/// Real HTTP download engine.
///
/// * Streams response bytes to `<final path>.part` in
///   `<app documents>/downloads`, renaming to the final name only when the
///   transfer is verifiably complete. Progress/speed/ETA are computed from
///   actual bytes received — never simulated.
/// * Pause keeps the `.part` file; resume sends `Range: bytes=<len>-`.
///   If the server ignores Range (200 instead of 206) the partial file is
///   discarded and the download restarts from zero, honestly reflected in
///   progress. A 416 response likewise restarts cleanly.
/// * Queue with [DownloadSettings.maxConcurrent] (default 2), FIFO.
/// * Automatic retry with exponential backoff (max [maxAutoRetries]) for
///   transient failures (network errors, 408/429/5xx, truncated bodies).
/// * Size guard ([DownloadSettings.maxFileSizeBytes], default 2 GiB):
///   oversized downloads are aborted and marked failed.
/// * Wi-Fi-only is checked before every start/resume via
///   [ConnectivityChecker] (see its docs for the current limitation).
/// * Tasks/history/favourites persist as JSON via [DownloadTaskStore];
///   downloads interrupted by process death are restored as paused.
///
/// Audio: an audio-only format is downloaded exactly as served. There is
/// **no** format conversion (e.g. MP4→MP3) — that would require FFmpeg,
/// which is not bundled; claiming conversion without it would be fake.
/// Metadata (title/size) comes from the URL and HTTP headers only.
///
/// Storage note: app-documents storage is app-private on Android. To make
/// finished files visible in the gallery/Downloads, the app should offer
/// "share/save" via share_plus / a MediaStore export (platform layer);
/// the engine exposes [DownloadTask.filePath] for that.
class DownloadEngine {
  DownloadEngine({
    Dio? dio,
    Future<Directory> Function()? downloadDirectoryProvider,
    DownloadTaskStore? store,
    DownloadNotifier? notifier,
    ConnectivityChecker? connectivity,
    YtDlpEngine? ytdlp,
    EngineUpdater? engineUpdater,
    DownloadSettings settings = const DownloadSettings(),
    this.maxAutoRetries = 3,
    this.retryBaseDelay = const Duration(seconds: 2),
  }) : _dio = dio ?? _defaultDio(),
       _downloadDirectoryProvider =
           downloadDirectoryProvider ?? _defaultDownloadDirectory,
       _store = store ?? FileDownloadTaskStore(),
       _notifier = notifier ?? LocalDownloadNotifier(),
       _connectivity = connectivity ?? const PlatformConnectivityChecker(),
       _ytdlp = ytdlp ?? YtDlpEngine(),
       _engineUpdater = engineUpdater,
       _settings = settings;

  final Dio _dio;
  final Future<Directory> Function() _downloadDirectoryProvider;
  final DownloadTaskStore _store;
  final DownloadNotifier _notifier;
  final ConnectivityChecker _connectivity;
  final YtDlpEngine _ytdlp;
  final int maxAutoRetries;
  final Duration retryBaseDelay;

  /// Refreshes the bundled yt-dlp before it is used; built on the same
  /// [YtDlpEngine] instance so version and update talk to one engine.
  EngineUpdater? _engineUpdater;
  EngineUpdater get engineUpdater =>
      _engineUpdater ??= EngineUpdater(engine: _ytdlp);

  DownloadSettings _settings;
  DownloadSettings get settings => _settings;

  final List<DownloadTask> _tasks = []; // insertion order (oldest first)
  final Map<String, _ActiveDownload> _active = {};
  final StreamController<List<DownloadTask>> _controller =
      StreamController<List<DownloadTask>>.broadcast();
  bool _initialized = false;
  bool _disposed = false;
  bool _pumping = false;
  bool _pumpAgain = false;
  int _idCounter = 0;
  DateTime _lastPersistAt = DateTime.fromMillisecondsSinceEpoch(0);

  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      // No receiveTimeout: large files on slow links are legitimate.
      // Stall detection is via speed/ETA display + user pause/cancel.
      followRedirects: true,
      maxRedirects: 5,
    ),
  );

  static Future<Directory> _defaultDownloadDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/downloads');
    await dir.create(recursive: true);
    return dir;
  }

  /// Newest first, matching history UI expectations.
  List<DownloadTask> get tasks => List.unmodifiable(_tasks.reversed);

  Stream<List<DownloadTask>> watchTasks() async* {
    yield tasks;
    yield* _controller.stream;
  }

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    final stored = await _store.load();
    var changed = false;
    for (final task in stored) {
      var restored = task;
      if (task.status == DownloadStatus.downloading) {
        // The process died mid-download. The .part file may allow resume,
        // but claiming it is still downloading would be a lie.
        restored = task.copyWith(
          status: DownloadStatus.paused,
          speedBytesPerSec: 0,
          eta: null,
          errorMessage:
              'Interrupted (app was closed). Resume to continue downloading.',
        );
        changed = true;
      } else if (task.status != DownloadStatus.queued) {
        restored = task.copyWith(speedBytesPerSec: 0, eta: null);
      }
      // Reconcile byte counts with what is actually on disk.
      final path = restored.filePath;
      if (path != null) {
        if (restored.status == DownloadStatus.completed) {
          if (!await File(path).exists()) {
            restored = restored.copyWith(
              status: DownloadStatus.failed,
              errorMessage:
                  'The downloaded file no longer exists on this device.',
            );
            changed = true;
          }
        } else if (restored.status == DownloadStatus.paused ||
            restored.status == DownloadStatus.failed ||
            restored.status == DownloadStatus.queued) {
          final part = File('$path.part');
          final onDisk = await part.exists() ? await part.length() : 0;
          if (onDisk != restored.downloadedBytes) {
            restored = restored.copyWith(
              downloadedBytes: onDisk,
              progress: _progress(onDisk, restored.totalBytes),
            );
            changed = true;
          }
        }
      }
      _tasks.add(restored);
    }
    _emit();
    if (changed) await _persist(force: true);
    unawaited(_pump());
  }

  /// Makes sure the bundled yt-dlp is current. Returns the outcome; never
  /// throws.
  Future<EngineUpdateResult> ensureEngineFresh() => engineUpdater.ensureFresh();

  /// Last refresh outcome, reported with a download failure so the message can
  /// name the yt-dlp that ran.
  EngineUpdateResult _lastEngineUpdate = const EngineUpdateResult(
    status: 'SKIPPED',
  );

  /// Refreshes yt-dlp in the background. Never awaited by a download: an
  /// update that is slow, offline or broken must not stall anything.
  Future<void> refreshEngineWhenIdle({Duration delay = Duration.zero}) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    // Not while something is downloading: the updater rewrites the engine
    // directory, and a download running through it would break.
    if (_active.isNotEmpty) return;
    try {
      _lastEngineUpdate = await ensureEngineFresh();
    } catch (_) {
      // Reported through _lastEngineUpdate on the next failure; never fatal.
    }
  }

  Future<void> updateSettings(DownloadSettings settings) async {
    _settings = settings;
    unawaited(_pump());
  }

  Future<DownloadTask> enqueue(
    MediaInfo info,
    MediaFormat format, {
    bool allowMetered = false,
  }) async {
    await init();
    // Don't queue the same file twice while it is already in flight.
    for (final task in _tasks) {
      // Same link AND same format: different qualities of one video are
      // separate downloads, so the selector has to match too.
      if (task.downloadUrl == format.downloadUrl &&
          task.formatSelector == format.formatSelector &&
          task.audioFormat == format.audioFormat &&
          (task.isActive || task.status == DownloadStatus.paused)) {
        return task;
      }
    }

    final dir = await _downloadDirectoryProvider();
    await dir.create(recursive: true);
    final fileName = FileNameSanitizer.sanitize(
      info.title,
      extension: format.container,
      forceExtension: true,
    );
    final filePath = await FileNameSanitizer.dedupePath(dir, fileName);

    var task = DownloadTask(
      id: _newId(format.downloadUrl),
      title: info.title,
      sourceUrl: info.sourceUrl,
      status: DownloadStatus.queued,
      totalBytes: format.sizeBytes,
      filePath: filePath,
      createdAt: DateTime.now(),
      downloadUrl: format.downloadUrl,
      formatLabel: format.label,
      container: format.container,
      formatSelector: format.formatSelector,
      extractAudio: format.extractAudio,
      audioFormat: format.audioFormat,
      allowMetered: allowMetered,
    );

    if (!UrlValidator.isValidHttpUrl(format.downloadUrl)) {
      task = task.copyWith(
        status: DownloadStatus.failed,
        errorMessage: 'Invalid download URL.',
      );
    } else if (format.sizeBytes != null &&
        format.sizeBytes! > _settings.maxFileSizeBytes) {
      task = task.copyWith(
        status: DownloadStatus.failed,
        errorMessage:
            'File is ${FormatUtils.formatBytes(format.sizeBytes!)}, larger '
            'than the ${FormatUtils.formatBytes(_settings.maxFileSizeBytes)} '
            'size limit in settings.',
      );
    }

    _tasks.add(task);
    _emit();
    await _persist(force: true);
    if (task.status == DownloadStatus.failed) {
      unawaited(_notifier.showFailed(task));
    } else {
      unawaited(_pump());
    }
    return task;
  }

  Future<void> pause(String id) async {
    final task = _byId(id);
    if (task == null) return;
    final active = _active[id];
    if (active != null) {
      active.pauseRequested = true;
      active.cancelToken.cancel('paused-by-user');
      if (task.formatSelector != null) unawaited(_ytdlp.cancel(id));
    } else if (task.status == DownloadStatus.queued) {
      _update(
        task.copyWith(
          status: DownloadStatus.paused,
          speedBytesPerSec: 0,
          eta: null,
          errorMessage: null,
        ),
      );
      await _persist(force: true);
      unawaited(_pump());
    }
  }

  Future<void> resume(String id) async {
    final task = _byId(id);
    if (task == null) return;
    if (task.status == DownloadStatus.paused ||
        task.status == DownloadStatus.failed ||
        task.status == DownloadStatus.canceled ||
        task.status == DownloadStatus.queued) {
      _update(
        task.copyWith(
          status: DownloadStatus.queued,
          speedBytesPerSec: 0,
          eta: null,
          errorMessage: null,
        ),
      );
      await _persist(force: true);
      unawaited(_pump());
    }
  }

  /// Manual retry: same as resume, for failed/canceled tasks.
  Future<void> retry(String id) => resume(id);

  Future<void> cancel(String id) async {
    final task = _byId(id);
    if (task == null || task.status == DownloadStatus.completed) return;
    final active = _active[id];
    if (active != null) {
      active.cancelRequested = true;
      active.cancelToken.cancel('canceled-by-user');
      if (task.formatSelector != null) unawaited(_ytdlp.cancel(id));
    } else {
      await _deletePartFile(task);
      _update(
        task.copyWith(
          status: DownloadStatus.canceled,
          speedBytesPerSec: 0,
          eta: null,
          errorMessage: null,
        ),
      );
      await _persist(force: true);
      unawaited(_notifier.cancel(task));
      unawaited(_pump());
    }
  }

  Future<void> delete(String id, {bool deleteFile = false}) async {
    final task = _byId(id);
    if (task == null) return;
    final active = _active[id];
    if (active != null) {
      active.cancelRequested = true;
      active.cancelToken.cancel('deleted-by-user');
      if (task.formatSelector != null) unawaited(_ytdlp.cancel(id));
      try {
        await active.future.timeout(const Duration(seconds: 10));
      } catch (_) {
        // Proceed with removal; the attempt's late updates find no task.
      }
    }
    final current = _byId(id) ?? task;
    if (deleteFile && current.filePath != null) {
      await _deleteFileQuietly(File(current.filePath!));
    }
    if (current.status != DownloadStatus.completed || deleteFile) {
      await _deletePartFile(current);
    }
    _tasks.removeWhere((t) => t.id == id);
    _emit();
    await _persist(force: true);
    unawaited(_notifier.cancel(current));
    unawaited(_pump());
  }

  Future<void> toggleFavorite(String id) async {
    final task = _byId(id);
    if (task == null) return;
    _update(task.copyWith(isFavorite: !task.isFavorite));
    await _persist(force: true);
  }

  /// Waits until nothing is queued or downloading (used by the WorkManager
  /// background task and tests). Returns false on timeout — e.g. queued
  /// tasks blocked by the Wi-Fi-only setting.
  Future<bool> waitUntilIdle({
    Duration timeout = const Duration(minutes: 9),
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      final busy =
          _active.isNotEmpty ||
          _tasks.any((t) => t.status == DownloadStatus.queued);
      if (!busy) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return false;
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final active in _active.values) {
      active.pauseRequested = true;
      active.cancelToken.cancel('engine-disposed');
    }
    for (final task in _tasks) {
      if (task.formatSelector != null) unawaited(_ytdlp.cancel(task.id));
    }
    await _controller.close();
  }

  // ---------------------------------------------------------------- queue

  Future<void> _pump() async {
    if (_disposed) return;
    if (_pumping) {
      _pumpAgain = true;
      return;
    }
    _pumping = true;
    try {
      while (!_disposed && _active.length < _settings.maxConcurrent) {
        final next = _tasks.firstWhere(
          (t) =>
              t.status == DownloadStatus.queued && !_active.containsKey(t.id),
          orElse: () => _sentinel,
        );
        if (identical(next, _sentinel)) break;

        // Wi-Fi-only gate. Only a verified non-Wi-Fi link blocks the queue:
        // an undeterminable type must not stall downloads forever (the old
        // dart:io checker reported "unknown" on every connected device).
        if (_settings.wifiOnly && !next.allowMetered) {
          final status = await _connectivity.check();
          final blocked =
              status == ConnectivityStatus.none ||
              status == ConnectivityStatus.other;
          if (blocked) {
            final message = status == ConnectivityStatus.none
                ? 'Waiting for a connection (Wi-Fi only is on).'
                : 'Waiting for Wi-Fi (Wi-Fi only is on). '
                      'Connect to Wi-Fi, then resume.';
            if (next.errorMessage != message) {
              _update(next.copyWith(errorMessage: message));
              await _persist(force: true);
            }
            break; // stays queued; resume()/settings/background work retries
          }
        }
        _start(next);
      }
    } finally {
      _pumping = false;
      if (_pumpAgain && !_disposed) {
        _pumpAgain = false;
        unawaited(_pump());
      }
    }
  }

  static final DownloadTask _sentinel = DownloadTask(
    id: '__none__',
    title: '',
    sourceUrl: '',
    status: DownloadStatus.canceled,
    createdAt: DateTime.fromMillisecondsSinceEpoch(0),
  );

  void _start(DownloadTask task) {
    final active = _ActiveDownload();
    _active[task.id] = active;
    active.future = _runWithRetries(task.id, active).whenComplete(() {
      _active.remove(task.id);
      unawaited(_pump());
    });
    unawaited(active.future);
  }

  Future<void> _runWithRetries(String id, _ActiveDownload active) async {
    var attempt = 0;
    while (true) {
      final outcome = await _attempt(id, active);
      switch (outcome.kind) {
        case _OutcomeKind.completed:
        case _OutcomeKind.paused:
        case _OutcomeKind.canceled:
        case _OutcomeKind.failedFinal:
          return;
        case _OutcomeKind.failedRetryable:
          attempt++;
          final task = _byId(id);
          if (task == null) return;
          if (attempt > maxAutoRetries) {
            final failed = task.copyWith(
              status: DownloadStatus.failed,
              speedBytesPerSec: 0,
              eta: null,
              errorMessage:
                  '${outcome.message} (gave up after $maxAutoRetries retries)',
            );
            _update(failed);
            await _persist(force: true);
            unawaited(_notifier.showFailed(failed));
            return;
          }
          final delay = retryBaseDelay * (1 << (attempt - 1));
          _update(
            task.copyWith(
              status: DownloadStatus.downloading,
              speedBytesPerSec: 0,
              eta: null,
              errorMessage:
                  '${outcome.message} Retrying in ${delay.inSeconds}s '
                  '(attempt ${attempt + 1})…',
            ),
          );
          await _persist(force: true);
          // Interruptible backoff so pause/cancel stay responsive.
          final deadline = DateTime.now().add(delay);
          while (DateTime.now().isBefore(deadline)) {
            if (active.pauseRequested) {
              await _finishPaused(id);
              return;
            }
            if (active.cancelRequested) {
              await _finishCanceled(id);
              return;
            }
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
          active.cancelToken = CancelToken();
      }
    }
  }

  // ------------------------------------------------------------- transfer

  Future<_Outcome> _attempt(String id, _ActiveDownload active) async {
    var task = _byId(id);
    if (task == null) return const _Outcome.canceled();
    final downloadUrl = task.downloadUrl;
    final filePath = task.filePath;
    if (downloadUrl == null || filePath == null) {
      return _failFinal(id, 'This download has no file URL and cannot resume.');
    }
    if (task.formatSelector != null) {
      return _attemptOnDevice(id, active);
    }

    final partFile = File('$filePath.part');
    await partFile.parent.create(recursive: true);
    var existing = await partFile.exists() ? await partFile.length() : 0;

    _update(
      task.copyWith(
        status: DownloadStatus.downloading,
        downloadedBytes: existing,
        progress: _progress(existing, task.totalBytes),
        speedBytesPerSec: 0,
        eta: null,
        errorMessage: null,
      ),
    );
    await _persist(force: true);

    IOSink? sink;
    try {
      final response = await _dio.getUri<ResponseBody>(
        Uri.parse(downloadUrl),
        cancelToken: active.cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          validateStatus: (_) => true,
          followRedirects: true,
          headers: existing > 0 ? {'Range': 'bytes=$existing-'} : null,
        ),
      );
      final status = response.statusCode ?? 0;

      if (status == 416 && existing > 0) {
        // Range not satisfiable: partial file is stale/complete-sized.
        // Discard it and restart cleanly on the next attempt.
        await _drainQuietly(response.data);
        await _deleteFileQuietly(partFile);
        return const _Outcome.retryable(
          'Server rejected the resume position; restarting from the beginning.',
        );
      }
      if (status == 401 || status == 403) {
        await _drainQuietly(response.data);
        return _failFinal(
          id,
          'The server refused access (HTTP $status). The link may have '
          'expired or require sign-in, which this app cannot bypass.',
        );
      }
      if (status == 404 || status == 410) {
        await _drainQuietly(response.data);
        return _failFinal(id, 'File not found on the server (HTTP $status).');
      }
      if (status == 408 || status == 429 || status >= 500) {
        await _drainQuietly(response.data);
        return _Outcome.retryable('Server error (HTTP $status).');
      }
      if (status < 200 || status >= 300) {
        await _drainQuietly(response.data);
        return _failFinal(id, 'Server returned HTTP $status.');
      }

      final contentType = response.headers
          .value('content-type')
          ?.split(';')
          .first
          .trim()
          .toLowerCase();
      if (contentType == 'text/html' ||
          contentType == 'application/xhtml+xml') {
        await _drainQuietly(response.data);
        return _failFinal(
          id,
          'That link now returns a web page instead of a media file '
          '(it may have expired). Nothing was saved.',
        );
      }

      final resumed = existing > 0 && status == 206;
      if (existing > 0 && !resumed) {
        // Server ignored Range: restart from zero rather than corrupting
        // the file by appending a full copy to the partial one.
        existing = 0;
      }

      int? total = task.totalBytes;
      final rangeTotal = _parseContentRangeTotal(
        response.headers.value('content-range'),
      );
      final contentLength = int.tryParse(
        response.headers.value('content-length') ?? '',
      );
      if (rangeTotal != null) {
        total = rangeTotal;
      } else if (contentLength != null) {
        total = resumed ? existing + contentLength : contentLength;
      }
      if (total != null && total > _settings.maxFileSizeBytes) {
        await _drainQuietly(response.data);
        await _deleteFileQuietly(partFile);
        return _failFinal(
          id,
          'File is ${FormatUtils.formatBytes(total)}, larger than the '
          '${FormatUtils.formatBytes(_settings.maxFileSizeBytes)} size '
          'limit in settings. Download aborted.',
        );
      }

      var downloaded = existing;
      task = _byId(id) ?? task;
      _update(
        task.copyWith(
          totalBytes: total,
          downloadedBytes: downloaded,
          progress: _progress(downloaded, total),
        ),
      );

      sink = partFile.openWrite(
        mode: resumed ? FileMode.append : FileMode.write,
      );
      final samples = <(DateTime, int)>[(DateTime.now(), downloaded)];
      var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

      final body = response.data;
      if (body == null) {
        return const _Outcome.retryable('Server sent an empty response.');
      }
      await for (final chunk in body.stream) {
        sink!.add(chunk);
        downloaded += chunk.length;
        if (downloaded > _settings.maxFileSizeBytes) {
          active.cancelToken.cancel('size-limit');
          await sink!.close();
          sink = null;
          await _deleteFileQuietly(partFile);
          return _failFinal(
            id,
            'Download exceeded the '
            '${FormatUtils.formatBytes(_settings.maxFileSizeBytes)} size '
            'limit and was aborted.',
          );
        }
        final now = DateTime.now();
        samples.add((now, downloaded));
        samples.removeWhere(
          (s) => now.difference(s.$1) > const Duration(seconds: 3),
        );
        if (now.difference(lastEmit) >= const Duration(milliseconds: 200)) {
          lastEmit = now;
          final speed = _rollingSpeed(samples);
          final current = _byId(id);
          if (current != null) {
            final updated = current.copyWith(
              downloadedBytes: downloaded,
              progress: _progress(downloaded, total),
              speedBytesPerSec: speed,
              eta: (total != null && speed > 0 && total > downloaded)
                  ? Duration(
                      milliseconds: ((total - downloaded) / speed * 1000)
                          .round(),
                    )
                  : null,
            );
            _update(updated);
            unawaited(_notifier.showProgress(updated));
            unawaited(_persist());
          }
        }
      }
      await sink!.flush();
      await sink!.close();
      sink = null;

      if (active.pauseRequested) {
        await _finishPaused(id, downloadedBytes: downloaded, total: total);
        return const _Outcome.paused();
      }
      if (active.cancelRequested) {
        await _finishCanceled(id);
        return const _Outcome.canceled();
      }
      if (total != null && downloaded < total) {
        return _Outcome.retryable(
          'Connection closed early (${FormatUtils.formatBytes(downloaded)} '
          'of ${FormatUtils.formatBytes(total)} received).',
        );
      }

      // Complete: move .part to its final name (re-deduping if a file
      // appeared at the destination meanwhile).
      var finalPath = filePath;
      if (await File(finalPath).exists()) {
        finalPath = await FileNameSanitizer.dedupePath(
          partFile.parent,
          finalPath.split('/').last,
        );
      }
      await partFile.rename(finalPath);
      final current = _byId(id);
      if (current != null) {
        final completed = current.copyWith(
          status: DownloadStatus.completed,
          progress: 1,
          downloadedBytes: downloaded,
          totalBytes: total ?? downloaded,
          speedBytesPerSec: 0,
          eta: null,
          filePath: finalPath,
          errorMessage: null,
        );
        _update(completed);
        await _persist(force: true);
        unawaited(_notifier.showCompleted(completed));
      }
      return const _Outcome.completed();
    } on DioException catch (e) {
      await _closeQuietly(sink);
      if (active.pauseRequested) {
        await _finishPaused(id);
        return const _Outcome.paused();
      }
      if (active.cancelRequested) {
        await _finishCanceled(id);
        return const _Outcome.canceled();
      }
      if (e.type == DioExceptionType.cancel) {
        // Canceled for a reason other than pause/cancel (e.g. dispose).
        await _finishPaused(id);
        return const _Outcome.paused();
      }
      return _Outcome.retryable(_describeNetworkError(e));
    } on FileSystemException catch (e) {
      await _closeQuietly(sink);
      return _failFinal(
        id,
        'Could not write the file on this device: ${e.message}',
      );
    } catch (e) {
      await _closeQuietly(sink);
      if (active.pauseRequested) {
        await _finishPaused(id);
        return const _Outcome.paused();
      }
      if (active.cancelRequested) {
        await _finishCanceled(id);
        return const _Outcome.canceled();
      }
      return _Outcome.retryable('Download interrupted: $e');
    }
  }

  /// Downloads through the on-device engine (yt-dlp + FFmpeg).
  ///
  /// yt-dlp resolves the page itself and writes the file, so there is no
  /// resumable HTTP stream here: a paused download restarts on resume, while
  /// yt-dlp's own `.part` file usually lets it continue where it stopped.
  Future<_Outcome> _attemptOnDevice(String id, _ActiveDownload active) async {
    var task = _byId(id);
    if (task == null) return const _Outcome.canceled();
    final filePath = task.filePath;
    final selector = task.formatSelector;
    if (filePath == null || selector == null) {
      return _failFinal(id, 'This download is missing its engine settings.');
    }

    final dir = File(filePath).parent;
    await dir.create(recursive: true);
    // Unique per task, so a cancelled download's leftovers never collide.
    final outputTemplate = '$id.%(ext)s';

    _update(
      task.copyWith(
        status: DownloadStatus.downloading,
        downloadedBytes: 0,
        progress: 0,
        speedBytesPerSec: 0,
        eta: null,
        errorMessage: null,
      ),
    );
    await _persist(force: true);

    StreamSubscription<YtDlpProgressEvent>? subscription;
    final samples = <(DateTime, int)>[];
    var lastEmit = DateTime.fromMillisecondsSinceEpoch(0);
    // The last engine refresh outcome, for the failure message: which yt-dlp
    // ran, and whether refreshing it worked.
    final engineUpdate = _lastEngineUpdate;

    try {
      await _ytdlp.init();
      // The engine refresh never runs in front of a download: a slow or
      // failing update must not turn into a task stuck at 0%. It runs in the
      // background while the queue is idle instead.
      unawaited(refreshEngineWhenIdle());
      subscription = _ytdlp.progress.where((e) => e.taskId == id).listen((
        event,
      ) {
        final current = _byId(id);
        if (current == null) return;
        final total = current.totalBytes;
        final downloaded = total == null
            ? current.downloadedBytes
            : (event.progress * total).round();
        final now = DateTime.now();
        samples.add((now, downloaded));
        samples.removeWhere(
          (s) => now.difference(s.$1) > const Duration(seconds: 3),
        );
        if (now.difference(lastEmit) < const Duration(milliseconds: 400)) {
          return;
        }
        lastEmit = now;
        final speed = _rollingSpeed(samples);
        final updated = current.copyWith(
          progress: event.progress,
          downloadedBytes: downloaded,
          speedBytesPerSec: speed,
          eta: event.etaSeconds == null
              ? null
              : Duration(seconds: event.etaSeconds!),
        );
        _update(updated);
        unawaited(_notifier.showProgress(updated));
        unawaited(_persist());
      });

      final producedPath = await _ytdlp.download(
        url: task.sourceUrl,
        formatSelector: selector,
        outputDir: dir.path,
        outputTemplate: outputTemplate,
        taskId: id,
        extractAudio: task.extractAudio,
        audioFormat: task.audioFormat,
      );
      await subscription.cancel();
      subscription = null;

      if (active.pauseRequested) {
        await _finishPaused(id);
        return const _Outcome.paused();
      }
      if (active.cancelRequested) {
        await _finishCanceled(id);
        return const _Outcome.canceled();
      }

      final produced = File(producedPath);
      if (!await produced.exists()) {
        return _failFinal(
          id,
          'The download finished but no file was found on the device.',
        );
      }
      final size = await produced.length();
      if (size > _settings.maxFileSizeBytes) {
        await _deleteFileQuietly(produced);
        return _failFinal(
          id,
          'File is ${FormatUtils.formatBytes(size)}, larger than the '
          '${FormatUtils.formatBytes(_settings.maxFileSizeBytes)} size '
          'limit in settings. Download deleted.',
        );
      }

      final extension = _extensionOf(producedPath) ?? task.container ?? 'mp4';
      var finalPath = filePath;
      if (!finalPath.toLowerCase().endsWith('.$extension')) {
        final base = FileNameSanitizer.sanitize(
          task.title,
          extension: extension,
          forceExtension: true,
        );
        finalPath = await FileNameSanitizer.dedupePath(dir, base);
      }
      if (produced.path != finalPath) {
        if (await File(finalPath).exists()) {
          finalPath = await FileNameSanitizer.dedupePath(
            dir,
            finalPath.split('/').last,
          );
        }
        await produced.rename(finalPath);
      }

      final current = _byId(id);
      if (current != null) {
        final completed = current.copyWith(
          status: DownloadStatus.completed,
          progress: 1,
          downloadedBytes: size,
          totalBytes: size,
          speedBytesPerSec: 0,
          eta: null,
          filePath: finalPath,
          errorMessage: null,
        );
        _update(completed);
        await _persist(force: true);
        unawaited(_notifier.showCompleted(completed));
      }
      return const _Outcome.completed();
    } on YtDlpException catch (e) {
      await subscription?.cancel();
      if (active.pauseRequested) {
        await _finishPaused(id);
        return const _Outcome.paused();
      }
      if (active.cancelRequested || e.cancelled) {
        await _finishCanceled(id);
        return const _Outcome.canceled();
      }
      return _Outcome.retryable(
        _describeEngineFailure(e.message, engineUpdate),
      );
    } catch (e) {
      await subscription?.cancel();
      if (active.pauseRequested) {
        await _finishPaused(id);
        return const _Outcome.paused();
      }
      if (active.cancelRequested) {
        await _finishCanceled(id);
        return const _Outcome.canceled();
      }
      return _Outcome.retryable('Download failed: $e');
    }
  }

  /// yt-dlp's own text, plus which engine ran and whether the refresh
  /// worked, so a failure can be read instead of guessed at.
  static String _describeEngineFailure(
    String message,
    EngineUpdateResult update,
  ) {
    final buffer = StringBuffer(message);
    buffer.write(' [${update.label}');
    if (update.failed) buffer.write(', engine update failed');
    buffer.write(']');
    return buffer.toString();
  }

  static String? _extensionOf(String path) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return null;
    return name.substring(dot + 1).toLowerCase();
  }

  Future<void> _finishPaused(
    String id, {
    int? downloadedBytes,
    int? total,
  }) async {
    final task = _byId(id);
    if (task == null) return;
    var bytes = downloadedBytes ?? task.downloadedBytes;
    final path = task.filePath;
    if (path != null) {
      final part = File('$path.part');
      if (await part.exists()) bytes = await part.length();
    }
    final paused = task.copyWith(
      status: DownloadStatus.paused,
      downloadedBytes: bytes,
      totalBytes: total ?? task.totalBytes,
      progress: _progress(bytes, total ?? task.totalBytes),
      speedBytesPerSec: 0,
      eta: null,
      errorMessage: null,
    );
    _update(paused);
    await _persist(force: true);
    unawaited(_notifier.cancel(paused));
  }

  Future<void> _finishCanceled(String id) async {
    final task = _byId(id);
    if (task == null) return;
    await _deletePartFile(task);
    final canceled = task.copyWith(
      status: DownloadStatus.canceled,
      speedBytesPerSec: 0,
      eta: null,
      errorMessage: null,
    );
    _update(canceled);
    await _persist(force: true);
    unawaited(_notifier.cancel(canceled));
  }

  _Outcome _failFinal(String id, String message) {
    final task = _byId(id);
    if (task != null) {
      final failed = task.copyWith(
        status: DownloadStatus.failed,
        speedBytesPerSec: 0,
        eta: null,
        errorMessage: message,
      );
      _update(failed);
      unawaited(_persist(force: true));
      unawaited(_notifier.showFailed(failed));
    }
    return const _Outcome.failedFinal();
  }

  // -------------------------------------------------------------- helpers

  DownloadTask? _byId(String id) {
    for (final task in _tasks) {
      if (task.id == id) return task;
    }
    return null;
  }

  void _update(DownloadTask task) {
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index < 0) return; // deleted while in flight
    _tasks[index] = task;
    _emit();
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(tasks);
  }

  Future<void> _persist({bool force = false}) async {
    final now = DateTime.now();
    if (!force && now.difference(_lastPersistAt) < const Duration(seconds: 2)) {
      return;
    }
    _lastPersistAt = now;
    try {
      await _store.save(List.of(_tasks));
    } catch (_) {
      // Persistence failure must not break an in-progress download;
      // state remains correct in memory for this session.
    }
  }

  String _newId(String seed) {
    _idCounter++;
    final random = Random().nextInt(1 << 30).toRadixString(16);
    return '${DateTime.now().microsecondsSinceEpoch}-$_idCounter-'
        '${FormatUtils.stableHash(seed)}-$random';
  }

  static double _progress(int downloaded, int? total) {
    if (total == null || total <= 0) return 0;
    return (downloaded / total).clamp(0.0, 1.0).toDouble();
  }

  static double _rollingSpeed(List<(DateTime, int)> samples) {
    if (samples.length < 2) return 0;
    final first = samples.first;
    final last = samples.last;
    final seconds = last.$1.difference(first.$1).inMilliseconds / 1000.0;
    if (seconds <= 0) return 0;
    return max(0, (last.$2 - first.$2) / seconds);
  }

  static int? _parseContentRangeTotal(String? header) {
    if (header == null) return null;
    final slash = header.lastIndexOf('/');
    if (slash < 0) return null;
    return int.tryParse(header.substring(slash + 1).trim());
  }

  String _describeNetworkError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Connection timed out.';
      case DioExceptionType.connectionError:
        return 'Network connection lost.';
      case DioExceptionType.badCertificate:
        return 'The server\'s security certificate could not be verified.';
      default:
        final status = e.response?.statusCode;
        return status != null
            ? 'Server returned HTTP $status.'
            : 'Network error during download.';
    }
  }

  Future<void> _deletePartFile(DownloadTask task) async {
    final path = task.filePath;
    if (path == null) return;
    await _deleteFileQuietly(File('$path.part'));
    if (task.formatSelector != null) {
      // The on-device engine writes `<taskId>.<ext>` (plus its own `.part`)
      // straight into the downloads folder; remove whatever it left behind.
      final dir = File(path).parent;
      try {
        if (await dir.exists()) {
          await for (final entity in dir.list()) {
            if (entity is File &&
                entity.path.split('/').last.startsWith('${task.id}.')) {
              await _deleteFileQuietly(entity);
            }
          }
        }
      } catch (_) {
        // Best effort: a leftover partial file must not break cancel/delete.
      }
    }
  }

  Future<void> _deleteFileQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _closeQuietly(IOSink? sink) async {
    try {
      await sink?.flush();
      await sink?.close();
    } catch (_) {}
  }

  Future<void> _drainQuietly(ResponseBody? body) async {
    if (body == null) return;
    try {
      final subscription = body.stream.listen((_) {}, onError: (_) {});
      await subscription.cancel();
    } catch (_) {}
  }
}

class _ActiveDownload {
  CancelToken cancelToken = CancelToken();
  bool pauseRequested = false;
  bool cancelRequested = false;
  late Future<void> future;
}

enum _OutcomeKind { completed, paused, canceled, failedRetryable, failedFinal }

class _Outcome {
  final _OutcomeKind kind;
  final String message;
  const _Outcome._(this.kind, [this.message = '']);
  const _Outcome.completed() : this._(_OutcomeKind.completed);
  const _Outcome.paused() : this._(_OutcomeKind.paused);
  const _Outcome.canceled() : this._(_OutcomeKind.canceled);
  const _Outcome.failedFinal() : this._(_OutcomeKind.failedFinal);
  const _Outcome.retryable(String message)
    : this._(_OutcomeKind.failedRetryable, message);
}
