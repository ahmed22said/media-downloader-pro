import 'package:dio/dio.dart';

import '../../core/utils/url_validator.dart';
import '../../domain/entities/media_info.dart';
import '../../domain/entities/platform_type.dart';
import '../../domain/providers/source_provider.dart';
import '../../domain/repositories/media_repository.dart';
import '../download/ytdlp_engine.dart';
import '../providers/dailymotion_provider.dart';
import '../providers/direct_url_provider.dart';
import '../providers/facebook_provider.dart';
import '../providers/instagram_provider.dart';
import '../providers/pinterest_provider.dart';
import '../providers/reddit_provider.dart';
import '../providers/soundcloud_provider.dart';
import '../providers/telegram_provider.dart';
import '../providers/threads_provider.dart';
import '../providers/tiktok_provider.dart';
import '../providers/twitch_provider.dart';
import '../providers/vimeo_provider.dart';
import '../providers/x_provider.dart';
import '../providers/youtube_provider.dart';

/// Validates the pasted URL, then resolves it.
///
/// * Direct media-file links keep their HTTP probe ([DirectUrlProvider]).
/// * Every other link is handed to the on-device engine (yt-dlp + FFmpeg),
///   which is what actually downloads from YouTube, TikTok, Instagram,
///   Facebook, X and the thousand-plus sites yt-dlp supports. Nothing goes
///   through a server: the phone does the work.
/// * If the engine cannot resolve a link (an unsupported site, a private or
///   age-gated post, a platform that requires cookies), the platform's own
///   [SourceProvider] still answers with its honest guidance instead of a
///   fabricated success.
class MediaRepositoryImpl implements MediaRepository {
  MediaRepositoryImpl({
    Dio? dio,
    Map<PlatformType, SourceProvider>? providers,
    YtDlpEngine? engine,
  }) : _providers = providers ?? _defaultProviders(dio),
       _engine = engine ?? YtDlpEngine();

  final Map<PlatformType, SourceProvider> _providers;
  final YtDlpEngine _engine;

  /// Highest resolution entries listed in the UI; the rest are redundant for
  /// a phone-sized download.
  static const int _maxVideoChoices = 4;

  static Map<PlatformType, SourceProvider> _defaultProviders(Dio? dio) {
    final list = <SourceProvider>[
      const TikTokProvider(),
      const InstagramProvider(),
      const FacebookProvider(),
      const YouTubeProvider(),
      const XProvider(),
      const PinterestProvider(),
      const RedditProvider(),
      const VimeoProvider(),
      const DailymotionProvider(),
      const TwitchProvider(),
      const SoundCloudProvider(),
      const TelegramProvider(),
      const ThreadsProvider(),
      DirectUrlProvider(dio: dio),
    ];
    return {for (final p in list) p.platform: p};
  }

  @override
  Future<AnalysisResult> analyze(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return const AnalysisError('Paste a link first.');
    }
    if (!UrlValidator.isValidHttpUrl(trimmed)) {
      return const AnalysisError(
        'That does not look like a valid link. Paste a full http:// or '
        'https:// URL.',
      );
    }
    final uri = Uri.parse(trimmed);
    final platform = UrlValidator.detectPlatform(trimmed);

    // A link that already points at a media file is fetched directly; there
    // is nothing for yt-dlp to extract.
    if (platform == PlatformType.directUrl) {
      final direct = _providers[PlatformType.directUrl];
      if (direct != null) return direct.analyze(uri);
    }

    final onDevice = await _analyzeOnDevice(trimmed, platform);
    if (onDevice != null) return onDevice;

    final provider = _providers[platform];
    if (provider != null) return provider.analyze(uri);

    return const AnalysisError(
      'This link could not be read. It may be private, age-restricted, or '
      'from a site the downloader does not support. Try the official app '
      'for that platform, or paste a direct link to a media file.',
    );
  }

  /// Resolves [url] with the on-device engine, or returns null when the
  /// engine cannot handle it so the caller can fall back.
  Future<AnalysisResult?> _analyzeOnDevice(
    String url,
    PlatformType platform,
  ) async {
    try {
      await _engine.init();
      final info = await _engine.getInfo(url);
      final formats = buildFormats(info, url);
      if (formats.isEmpty) return null;
      return AnalysisSuccess(
        MediaInfo(
          id: info.id ?? '${url.hashCode}',
          title: info.title,
          sourceUrl: info.webpageUrl ?? url,
          thumbnailUrl: info.thumbnailUrl,
          duration: info.durationSeconds == null
              ? null
              : Duration(seconds: info.durationSeconds!),
          formats: formats,
          platform: platform,
          sourceLabel: platform == PlatformType.unknown
              ? _sourceLabel(info.extractor)
              : null,
        ),
      );
    } catch (_) {
      // Engine unavailable, offline, or the site refused: fall through to
      // the platform's own answer rather than inventing formats.
      return null;
    }
  }

  /// Turns yt-dlp's format list into the handful of choices the UI offers.
  ///
  /// Selectors are used instead of raw format ids so the same choice works on
  /// every site and picks the matching audio track automatically:
  /// `bv*+ba/b` is "best video + best audio, falling back to a single file",
  /// and `bv*[height<=720]+ba/b[height<=720]` caps the resolution.
  static List<MediaFormat> buildFormats(YtDlpInfo info, String pageUrl) {
    final formats = <MediaFormat>[];
    final heights = <int>{};
    for (final f in info.formats) {
      final height = f.height;
      if (f.hasVideo && height != null && height > 0) heights.add(height);
    }
    final sortedHeights = heights.toList()..sort((a, b) => b.compareTo(a));
    final videoChoices = sortedHeights.take(_maxVideoChoices).toList();

    if (videoChoices.isEmpty) {
      // Audio-only source (podcast, music track): one "best" entry.
      formats.add(
        MediaFormat(
          id: 'best',
          label: 'Best',
          container: 'mp4',
          downloadUrl: pageUrl,
          formatSelector: 'bv*+ba/b',
        ),
      );
    } else {
      final best = videoChoices.first;
      formats.add(
        MediaFormat(
          id: 'v$best',
          label: 'Best',
          container: 'mp4',
          height: best,
          downloadUrl: pageUrl,
          formatSelector: 'bv*+ba/b',
          sizeBytes: _sizeForHeight(info, best),
        ),
      );
      for (final height in videoChoices.skip(1)) {
        formats.add(
          MediaFormat(
            id: 'v$height',
            label: '${height}p',
            container: 'mp4',
            height: height,
            downloadUrl: pageUrl,
            formatSelector: 'bv*[height<=$height]+ba/b[height<=$height]',
            sizeBytes: _sizeForHeight(info, height),
          ),
        );
      }
    }

    formats.add(
      MediaFormat(
        id: 'audio-m4a',
        label: 'Audio (m4a)',
        container: 'm4a',
        isAudioOnly: true,
        downloadUrl: pageUrl,
        formatSelector: 'ba/b',
        extractAudio: true,
        audioFormat: 'm4a',
      ),
    );
    formats.add(
      MediaFormat(
        id: 'audio-mp3',
        label: 'MP3',
        container: 'mp3',
        isAudioOnly: true,
        downloadUrl: pageUrl,
        formatSelector: 'ba/b',
        extractAudio: true,
        audioFormat: 'mp3',
      ),
    );
    return formats;
  }

  /// Exact size of a single-file format at [height], when the site reports
  /// one. Merged video+audio downloads are bigger, so no guess is offered.
  static int? _sizeForHeight(YtDlpInfo info, int height) {
    for (final f in info.formats) {
      if (f.height == height &&
          f.hasVideo &&
          f.hasAudio &&
          f.filesize != null) {
        return f.filesize;
      }
    }
    return null;
  }

  static String? _sourceLabel(String? extractor) {
    final name = extractor?.trim();
    if (name == null || name.isEmpty) return null;
    final base = name.split(':').first;
    if (base.isEmpty) return name;
    return base[0].toUpperCase() + base.substring(1);
  }
}
