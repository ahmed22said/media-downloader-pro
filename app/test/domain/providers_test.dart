import 'package:flutter_test/flutter_test.dart';
import '../../lib/data/providers/dailymotion_provider.dart';
import '../../lib/data/providers/facebook_provider.dart';
import '../../lib/data/providers/instagram_provider.dart';
import '../../lib/data/providers/pinterest_provider.dart';
import '../../lib/data/providers/reddit_provider.dart';
import '../../lib/data/providers/soundcloud_provider.dart';
import '../../lib/data/providers/telegram_provider.dart';
import '../../lib/data/providers/threads_provider.dart';
import '../../lib/data/providers/tiktok_provider.dart';
import '../../lib/data/providers/twitch_provider.dart';
import '../../lib/data/providers/vimeo_provider.dart';
import '../../lib/data/providers/x_provider.dart';
import '../../lib/data/providers/youtube_provider.dart';
import '../../lib/data/repositories/media_repository_impl.dart';
import '../../lib/domain/entities/platform_type.dart';
import '../../lib/domain/providers/source_provider.dart';
import '../../lib/domain/repositories/media_repository.dart';

void main() {
  final providers = <SourceProvider>[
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
  ];

  group('platform providers are honest limitations', () {
    for (final provider in providers) {
      test('${provider.platform.label} returns AnalysisLimitation', () async {
        final result =
            await provider.analyze(Uri.parse('https://example.com/whatever'));
        expect(result, isA<AnalysisLimitation>());
        final limitation = result as AnalysisLimitation;
        expect(limitation.platform, provider.platform);
        expect(limitation.message, contains('not authorized'));
        expect(limitation.officialGuidance.trim(), isNotEmpty);
        // Never a fabricated success.
        expect(result, isNot(isA<AnalysisSuccess>()));
      });
    }

    test('all non-direct platforms are covered', () {
      final covered = providers.map((p) => p.platform).toSet();
      for (final platform in PlatformType.values) {
        if (platform == PlatformType.directUrl ||
            platform == PlatformType.unknown) {
          continue;
        }
        expect(covered, contains(platform),
            reason: 'missing provider for ${platform.name}');
      }
    });
  });

  group('MediaRepositoryImpl dispatch', () {
    final repo = MediaRepositoryImpl();

    test('youtube link -> limitation with official guidance', () async {
      final result = await repo.analyze('https://youtu.be/abc123');
      expect(result, isA<AnalysisLimitation>());
      final limitation = result as AnalysisLimitation;
      expect(limitation.platform, PlatformType.youtube);
      expect(limitation.officialGuidance, contains('Premium'));
    });

    test('invalid URL -> error', () async {
      expect(await repo.analyze('not a url'), isA<AnalysisError>());
      expect(await repo.analyze(''), isA<AnalysisError>());
      expect(await repo.analyze('ftp://example.com/a.mp4'),
          isA<AnalysisError>());
    });

    test('unknown site -> error explaining direct links', () async {
      final result = await repo.analyze('https://example.com/article');
      expect(result, isA<AnalysisError>());
      expect((result as AnalysisError).message, contains('direct link'));
    });
  });
}
