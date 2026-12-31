import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

/// One downloadable representation reported by yt-dlp.
class YtDlpFormat {
  const YtDlpFormat({
    this.formatId,
    this.ext,
    this.width,
    this.height,
    this.fps,
    this.vcodec,
    this.acodec,
    this.filesize,
    this.tbr,
    this.formatNote,
  });

  final String? formatId;
  final String? ext;
  final int? width;
  final int? height;
  final int? fps;
  final String? vcodec;
  final String? acodec;
  final int? filesize;
  final int? tbr;
  final String? formatNote;

  /// True when the stream carries a picture (yt-dlp reports `none` otherwise).
  bool get hasVideo => vcodec != null && vcodec != 'none';

  /// True when the stream carries sound.
  bool get hasAudio => acodec != null && acodec != 'none';

  factory YtDlpFormat.fromJson(Map<String, dynamic> json) {
    return YtDlpFormat(
      formatId: json['format_id']?.toString(),
      ext: json['ext']?.toString(),
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      fps: (json['fps'] as num?)?.toInt(),
      vcodec: json['vcodec']?.toString(),
      acodec: json['acodec']?.toString(),
      filesize:
          (json['filesize'] as num?)?.toInt() ??
          (json['filesize_approx'] as num?)?.toInt(),
      tbr: (json['tbr'] as num?)?.toInt(),
      formatNote: json['format_note']?.toString(),
    );
  }
}

/// yt-dlp's metadata for one link (`--dump-single-json`).
class YtDlpInfo {
  const YtDlpInfo({
    required this.title,
    required this.formats,
    this.id,
    this.thumbnailUrl,
    this.durationSeconds,
    this.webpageUrl,
    this.extractor,
    this.uploader,
    this.isLive = false,
  });

  final String title;
  final List<YtDlpFormat> formats;
  final String? id;
  final String? thumbnailUrl;
  final int? durationSeconds;
  final String? webpageUrl;
  final String? extractor;
  final String? uploader;
  final bool isLive;

  factory YtDlpInfo.fromJson(Map<String, dynamic> json) {
    final rawFormats = json['formats'];
    final formats = <YtDlpFormat>[];
    if (rawFormats is List) {
      for (final entry in rawFormats) {
        if (entry is Map) {
          formats.add(YtDlpFormat.fromJson(entry.cast<String, dynamic>()));
        }
      }
    }
    final duration = (json['duration'] as num?)?.toInt();
    return YtDlpInfo(
      title: (json['title'] ?? json['fulltitle'] ?? json['id'] ?? 'Media')
          .toString(),
      formats: formats,
      id: json['id']?.toString(),
      thumbnailUrl: (json['thumbnail'] ?? json['thumbnail_url'])?.toString(),
      durationSeconds: duration,
      webpageUrl: (json['webpage_url'] ?? json['original_url'])?.toString(),
      extractor: (json['extractor_key'] ?? json['extractor'])?.toString(),
      uploader: json['uploader']?.toString(),
      isLive: json['is_live'] == true,
    );
  }
}

/// A progress tick for one running download.
class YtDlpProgressEvent {
  const YtDlpProgressEvent({
    required this.taskId,
    required this.progress,
    this.etaSeconds,
  });

  final String taskId;

  /// 0.0–1.0 as reported by yt-dlp.
  final double progress;
  final int? etaSeconds;
}

/// Failure from the on-device engine, with yt-dlp's own message kept intact
/// so the UI can show what actually went wrong.
class YtDlpException implements Exception {
  const YtDlpException(this.message, {this.cancelled = false});

  final String message;
  final bool cancelled;

  @override
  String toString() => message;
}

/// On-device download engine: yt-dlp + FFmpeg running inside the app.
///
/// Nothing leaves the phone except the requests yt-dlp itself makes to the
/// platform being downloaded from. [update] fetches the latest yt-dlp release
/// so a platform-side change can be fixed without shipping a new APK.
class YtDlpEngine {
  YtDlpEngine({MethodChannel? channel, EventChannel? events})
    : _channel =
          channel ?? const MethodChannel('com.mediadownloader.pro/ytdlp'),
      _events =
          events ??
          const EventChannel('com.mediadownloader.pro/ytdlp_progress');

  final MethodChannel _channel;
  final EventChannel _events;

  Stream<YtDlpProgressEvent>? _progress;
  Future<void>? _initFuture;

  /// Progress ticks for every running download, keyed by task id.
  Stream<YtDlpProgressEvent> get progress {
    return _progress ??= _events
        .receiveBroadcastStream()
        .map((event) {
          final map = (event as Map).cast<Object?, Object?>();
          final progress = (map['progress'] as num?)?.toDouble() ?? 0;
          return YtDlpProgressEvent(
            taskId: map['taskId']?.toString() ?? '',
            progress: progress.clamp(0.0, 1.0),
            etaSeconds: (map['etaSeconds'] as num?)?.toInt(),
          );
        })
        .handleError((Object _) {
          // No engine attached (tests, or a non-Android host): no ticks.
        });
  }

  /// Unpacks the bundled Python runtime and FFmpeg once per install.
  Future<void> init() async {
    final pending = _initFuture;
    if (pending != null) return pending;
    final future = _invoke<Object?>('init');
    _initFuture = future;
    try {
      await future;
    } catch (_) {
      _initFuture = null;
      rethrow;
    }
  }

  /// Installed yt-dlp version, e.g. `2025.11.12`.
  Future<String?> version() async {
    try {
      return await _invoke<String>('version');
    } catch (_) {
      return null;
    }
  }

  /// Fetches the latest yt-dlp release and returns the engine's status:
  /// `DONE`, `ALREADY_UP_TO_DATE`, or `ERROR`.
  Future<String> update() async {
    final status = await _invoke<String>('update');
    return status ?? 'ERROR';
  }

  /// Metadata for [url] without downloading anything.
  Future<YtDlpInfo> getInfo(String url) async {
    final raw = await _invoke<String>('info', {'url': url});
    if (raw == null || raw.trim().isEmpty) {
      throw const YtDlpException('The downloader returned no information.');
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const YtDlpException('The downloader returned unexpected data.');
    }
    return YtDlpInfo.fromJson(decoded.cast<String, dynamic>());
  }

  /// Downloads [url] with [formatSelector] into [outputDir] and returns the
  /// finished file's absolute path.
  Future<String> download({
    required String url,
    required String formatSelector,
    required String outputDir,
    required String outputTemplate,
    required String taskId,
    bool extractAudio = false,
    String? audioFormat,
  }) async {
    final path = await _invoke<String>('download', {
      'url': url,
      'formatSelector': formatSelector,
      'outputDir': outputDir,
      'outputTemplate': outputTemplate,
      'taskId': taskId,
      'extractAudio': extractAudio,
      'audioFormat': audioFormat,
    });
    if (path == null || path.isEmpty) {
      throw const YtDlpException('The downloader finished without a file.');
    }
    return path;
  }

  /// Stops a running download. Safe to call for an unknown task id.
  Future<void> cancel(String taskId) async {
    try {
      await _invoke<bool>('cancel', {'taskId': taskId});
    } catch (_) {
      // Nothing to stop.
    }
  }

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException catch (e) {
      if (e.code == 'CANCELLED') {
        throw const YtDlpException('cancelled', cancelled: true);
      }
      final message = e.message?.trim();
      throw YtDlpException(
        message == null || message.isEmpty
            ? 'The on-device downloader failed (${e.code}).'
            : message,
      );
    } on MissingPluginException {
      throw const YtDlpException(
        'The on-device downloader is not available on this build.',
      );
    }
  }
}
