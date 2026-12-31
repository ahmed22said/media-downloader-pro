import 'package:flutter_test/flutter_test.dart';
import 'package:media_downloader_pro/features/scheduler/domain/queue_logic.dart';
import 'package:media_downloader_pro/features/scheduler/domain/social_platform.dart';

void main() {
  group('CaptionValidator', () {
    test('real platform limits', () {
      expect(SocialPlatform.x.captionLimit, 280);
      expect(SocialPlatform.instagram.captionLimit, 2200);
      expect(SocialPlatform.tiktok.captionLimit, 2200);
      expect(SocialPlatform.facebook.captionLimit, 63206);
      expect(SocialPlatform.linkedin.captionLimit, 3000);
      expect(SocialPlatform.threads.captionLimit, 500);
      expect(SocialPlatform.telegram.captionLimit, 1024);
      expect(SocialPlatform.youtube.captionLimit, 5000);
    });

    test('fits / remaining at the boundary', () {
      final exactly = 'a' * 280;
      expect(CaptionValidator.fits(exactly, SocialPlatform.x), isTrue);
      expect(CaptionValidator.remaining(exactly, SocialPlatform.x), 0);
      expect(CaptionValidator.fits('${exactly}a', SocialPlatform.x), isFalse);
      expect(CaptionValidator.remaining('${exactly}a', SocialPlatform.x), -1);
    });

    test('counts Arabic text by characters', () {
      expect(CaptionValidator.charCount('مرحبا'), 5);
      expect(CaptionValidator.fits('مرحبا بالعالم', SocialPlatform.x), isTrue);
    });

    test('overLimit reports per-platform overflow', () {
      final caption = 'a' * 600;
      final over = CaptionValidator.overLimit(
        caption: caption,
        targets: const [SocialPlatform.x, SocialPlatform.instagram],
      );
      expect(over, {SocialPlatform.x: 320});
    });

    test('per-platform override replaces the main caption', () {
      final over = CaptionValidator.overLimit(
        caption: 'a' * 600,
        targets: const [SocialPlatform.x],
        overrides: const {SocialPlatform.x: 'short version'},
      );
      expect(over, isEmpty);
    });

    test('override can itself be over the limit', () {
      final over = CaptionValidator.overLimit(
        caption: 'short',
        targets: const [SocialPlatform.threads],
        overrides: {SocialPlatform.threads: 'a' * 501},
      );
      expect(over, {SocialPlatform.threads: 1});
    });
  });
}
