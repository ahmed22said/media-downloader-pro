import 'package:dio/dio.dart';

import '../../core/utils/format_utils.dart';
import '../../core/utils/url_validator.dart';
import '../../domain/entities/media_info.dart';
import '../../domain/entities/platform_type.dart';
import '../../domain/providers/source_provider.dart';
import '../../domain/repositories/media_repository.dart';

/// Handles direct media-file URLs — the one genuinely authorised download
/// route this app supports (files the user owns, hosts, or has permission
/// to save, e.g. from their own server or an owner-enabled download link).
///
/// The URL is really probed over HTTP: a HEAD request first, falling back
/// to a 1-byte Range GET when the server refuses HEAD or omits the headers
/// we need. Nothing is fabricated: title comes from the file name, size
/// from `Content-Length`/`Content-Range`, container from the extension or
/// MIME type. Duration/resolution/bitrate are left null because reading
/// them would require downloading and parsing the file (no FFmpeg/ffprobe
/// is bundled — see the download engine notes).
class DirectUrlProvider implements SourceProvider {
  DirectUrlProvider({Dio? dio}) : _dio = dio ?? _defaultDio();

  final Dio _dio;

  static Dio _defaultDio() => Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 20),
          followRedirects: true,
          maxRedirects: 5,
          headers: const {'Accept': 'video/*,audio/*,*/*;q=0.1'},
        ),
      );

  @override
  PlatformType get platform => PlatformType.directUrl;

  static const Map<String, String> _mimeToExtension = {
    'video/mp4': 'mp4',
    'video/webm': 'webm',
    'video/quicktime': 'mov',
    'video/x-matroska': 'mkv',
    'video/mpeg': 'mpeg',
    'video/3gpp': '3gp',
    'audio/mpeg': 'mp3',
    'audio/mp4': 'm4a',
    'audio/x-m4a': 'm4a',
    'audio/wav': 'wav',
    'audio/x-wav': 'wav',
    'audio/ogg': 'ogg',
    'audio/flac': 'flac',
    'audio/aac': 'aac',
  };

  static const Set<String> _audioExtensions = {
    'mp3',
    'm4a',
    'wav',
    'ogg',
    'flac',
    'aac',
  };

  @override
  Future<AnalysisResult> analyze(Uri url) async {
    try {
      var probe = await _head(url);
      if (probe == null ||
          probe.statusCode == 403 ||
          probe.statusCode == 405 ||
          probe.statusCode == 501 ||
          (probe.isSuccess && probe.contentType == null && probe.sizeBytes == null)) {
        probe = await _rangeProbe(url) ?? probe;
      }
      if (probe == null) {
        return const AnalysisError(
            'Could not reach that link. Check the URL and your connection, then try again.');
      }
      return _resultFromProbe(url, probe);
    } on DioException catch (e) {
      return AnalysisError(_describeDioError(e));
    } catch (_) {
      return const AnalysisError(
          'Could not analyse that link. Check the URL and try again.');
    }
  }

  Future<_Probe?> _head(Uri url) async {
    try {
      final response = await _dio.headUri<void>(
        url,
        options: Options(validateStatus: (_) => true),
      );
      return _Probe.fromHeaders(
        statusCode: response.statusCode ?? 0,
        headers: response.headers,
        finalUrl: response.realUri,
      );
    } on DioException catch (e) {
      if (e.response != null) {
        return _Probe.fromHeaders(
          statusCode: e.response!.statusCode ?? 0,
          headers: e.response!.headers,
          finalUrl: e.response!.realUri,
        );
      }
      // Connection/timeout errors: let the Range probe try once, and let
      // the caller surface a real error if that also fails.
      return null;
    }
  }

  /// GET with `Range: bytes=0-0`, reading headers only — the body stream is
  /// cancelled immediately so we never download the whole file to probe it,
  /// even if the server ignores the Range header.
  Future<_Probe?> _rangeProbe(Uri url) async {
    final response = await _dio.getUri<ResponseBody>(
      url,
      options: Options(
        responseType: ResponseType.stream,
        validateStatus: (_) => true,
        headers: const {'Range': 'bytes=0-0'},
      ),
    );
    final body = response.data;
    if (body != null) {
      final subscription = body.stream.listen((_) {}, onError: (_) {});
      await subscription.cancel();
    }
    return _Probe.fromHeaders(
      statusCode: response.statusCode ?? 0,
      headers: response.headers,
      finalUrl: response.realUri,
    );
  }

  AnalysisResult _resultFromProbe(Uri requestedUrl, _Probe probe) {
    final status = probe.statusCode;
    if (status == 404 || status == 410) {
      return AnalysisError(
          'That file was not found (the server returned $status). '
          'The link may have expired or been removed.');
    }
    if (status == 401 || status == 403) {
      return const AnalysisError(
          'That link requires sign-in or permission this app does not have '
          '(the server returned 403/401). This app cannot bypass logins or '
          'paywalls — download the file through the site you have access to, '
          'or paste a direct link you are authorised to use.');
    }
    if (!probe.isSuccess) {
      return AnalysisError(
          'The server returned HTTP $status for that link, so it cannot be downloaded.');
    }

    final mime = probe.mimeType;
    final pathExtension = UrlValidator.fileExtension(probe.finalUrl.path) ??
        UrlValidator.fileExtension(requestedUrl.path);
    final isMediaMime =
        mime != null && (mime.startsWith('video/') || mime.startsWith('audio/'));
    final isGenericBinary = mime == null ||
        mime == 'application/octet-stream' ||
        mime == 'binary/octet-stream';
    final hasMediaExtension = pathExtension != null &&
        (UrlValidator.directMediaExtensions.contains(pathExtension) ||
            _audioExtensions.contains(pathExtension));

    if (!isMediaMime && !(isGenericBinary && hasMediaExtension)) {
      return AnalysisError(
        mime == null
            ? 'That link does not point to a media file this app can download.'
            : 'That link points to "$mime" content, not a downloadable '
                'video/audio file. Paste a direct link to a media file '
                '(for example ending in .mp4 or .mp3) that you are '
                'authorised to download.',
      );
    }

    final container =
        pathExtension ?? _mimeToExtension[mime] ?? (mime!.startsWith('audio/') ? 'm4a' : 'mp4');
    final isAudioOnly = (mime?.startsWith('audio/') ?? false) ||
        _audioExtensions.contains(container);
    final size = probe.sizeBytes;
    final label = StringBuffer(container.toUpperCase());
    if (isAudioOnly) label.write(' • Audio');
    if (size != null) label.write(' • ${FormatUtils.formatBytes(size)}');

    final title = _titleFromUrl(probe.finalUrl, requestedUrl);
    final downloadUrl = probe.finalUrl.toString();
    return AnalysisSuccess(
      MediaInfo(
        id: 'direct-${FormatUtils.stableHash(downloadUrl)}',
        title: title,
        sourceUrl: requestedUrl.toString(),
        formats: [
          MediaFormat(
            id: 'direct-$container',
            label: label.toString(),
            container: container,
            sizeBytes: size,
            isAudioOnly: isAudioOnly,
            downloadUrl: downloadUrl,
          ),
        ],
        platform: PlatformType.directUrl,
      ),
    );
  }

  String _titleFromUrl(Uri finalUrl, Uri requestedUrl) {
    for (final uri in [finalUrl, requestedUrl]) {
      final segment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
      if (segment.isEmpty) continue;
      var name = Uri.decodeComponent(segment);
      final dot = name.lastIndexOf('.');
      if (dot > 0) name = name.substring(0, dot);
      name = name.replaceAll(RegExp(r'[_-]+'), ' ').trim();
      if (name.isNotEmpty) return name;
    }
    return 'Media from ${requestedUrl.host}';
  }

  String _describeDioError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'The server took too long to respond. Check your connection and try again.';
      case DioExceptionType.connectionError:
        return 'Could not connect to that server. Check the URL and your connection.';
      case DioExceptionType.badCertificate:
        return 'That site\'s security certificate could not be verified, so the link was not opened.';
      default:
        final status = e.response?.statusCode;
        if (status != null) {
          return 'The server returned HTTP $status for that link.';
        }
        return 'Could not reach that link. Check the URL and your connection, then try again.';
    }
  }
}

class _Probe {
  final int statusCode;
  final String? contentType;
  final int? sizeBytes;
  final Uri finalUrl;

  const _Probe({
    required this.statusCode,
    required this.contentType,
    required this.sizeBytes,
    required this.finalUrl,
  });

  bool get isSuccess => statusCode >= 200 && statusCode < 300;

  /// MIME type without parameters, lower-cased.
  String? get mimeType {
    final raw = contentType;
    if (raw == null) return null;
    final mime = raw.split(';').first.trim().toLowerCase();
    return mime.isEmpty ? null : mime;
  }

  factory _Probe.fromHeaders({
    required int statusCode,
    required Headers headers,
    required Uri finalUrl,
  }) {
    int? size;
    // Content-Range: bytes 0-0/123456  (total after the slash)
    final range = headers.value('content-range');
    if (range != null) {
      final slash = range.lastIndexOf('/');
      if (slash >= 0) {
        size = int.tryParse(range.substring(slash + 1).trim());
      }
    }
    if (size == null && statusCode != 206) {
      // On a 206 without Content-Range, Content-Length is only the range
      // length (1 byte for our probe), not the file size — don't use it.
      size = int.tryParse(headers.value('content-length') ?? '');
    }
    return _Probe(
      statusCode: statusCode,
      contentType: headers.value('content-type'),
      sizeBytes: (size != null && size > 0) ? size : null,
      finalUrl: finalUrl,
    );
  }
}
