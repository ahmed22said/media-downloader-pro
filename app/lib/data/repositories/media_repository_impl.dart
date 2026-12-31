import 'package:dio/dio.dart';

import '../../core/utils/url_validator.dart';
import '../../domain/entities/platform_type.dart';
import '../../domain/providers/source_provider.dart';
import '../../domain/repositories/media_repository.dart';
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

/// Validates the pasted URL, detects its platform, and dispatches to that
/// platform's [SourceProvider].
///
/// Only [PlatformType.directUrl] can produce [AnalysisSuccess]; every
/// recognised platform returns its provider's honest [AnalysisLimitation]
/// because none of them authorise third-party downloading.
class MediaRepositoryImpl implements MediaRepository {
  MediaRepositoryImpl({Dio? dio, Map<PlatformType, SourceProvider>? providers})
      : _providers = providers ?? _defaultProviders(dio);

  final Map<PlatformType, SourceProvider> _providers;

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
          'https:// URL.');
    }
    final uri = Uri.parse(trimmed);
    final platform = UrlValidator.detectPlatform(trimmed);
    if (platform == PlatformType.unknown) {
      return const AnalysisError(
          'This link is not from a platform this app recognises, and it '
          'does not point directly to a media file. Paste a direct link '
          'to a video/audio file you are authorised to download (for '
          'example ending in .mp4 or .mp3), or a link from a supported '
          'platform to see the official save options.');
    }
    final provider = _providers[platform];
    if (provider == null) {
      return AnalysisError(
          '${platform.label} links are not supported by this app.');
    }
    return provider.analyze(uri);
  }
}
