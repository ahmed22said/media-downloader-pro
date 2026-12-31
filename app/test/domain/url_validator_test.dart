import 'package:flutter_test/flutter_test.dart';
import '../../lib/core/utils/url_validator.dart';
import '../../lib/domain/entities/platform_type.dart';

void main() {
  group('isValidHttpUrl', () {
    test('accepts http/https URLs', () {
      expect(UrlValidator.isValidHttpUrl('https://www.youtube.com/watch?v=abc'),
          isTrue);
      expect(UrlValidator.isValidHttpUrl('http://example.com/video.mp4'),
          isTrue);
      expect(UrlValidator.isValidHttpUrl('https://vm.tiktok.com/ZMabc/'),
          isTrue);
      expect(UrlValidator.isValidHttpUrl('http://192.168.1.10:8080/a.mp3'),
          isTrue);
      expect(UrlValidator.isValidHttpUrl('http://localhost:3000/a.mp4'),
          isTrue);
    });

    test('rejects invalid input', () {
      expect(UrlValidator.isValidHttpUrl(''), isFalse);
      expect(UrlValidator.isValidHttpUrl('   '), isFalse);
      expect(UrlValidator.isValidHttpUrl('not a url'), isFalse);
      expect(UrlValidator.isValidHttpUrl('youtube.com/watch?v=abc'), isFalse);
      expect(UrlValidator.isValidHttpUrl('ftp://example.com/a.mp4'), isFalse);
      expect(UrlValidator.isValidHttpUrl('javascript:alert(1)'), isFalse);
      expect(UrlValidator.isValidHttpUrl('https://'), isFalse);
      expect(UrlValidator.isValidHttpUrl('https://exa mple.com/a.mp4'),
          isFalse);
    });
  });

  group('detectPlatform', () {
    final cases = <String, PlatformType>{
      // TikTok incl. short domains
      'https://www.tiktok.com/@user/video/123': PlatformType.tiktok,
      'https://vm.tiktok.com/ZMabc123/': PlatformType.tiktok,
      'https://vt.tiktok.com/ZSabc/': PlatformType.tiktok,
      'https://m.tiktok.com/v/123.html': PlatformType.tiktok,
      // Instagram
      'https://www.instagram.com/reel/ABC123/': PlatformType.instagram,
      'https://instagr.am/p/ABC123/': PlatformType.instagram,
      // Facebook incl. short domain
      'https://www.facebook.com/watch/?v=123': PlatformType.facebook,
      'https://m.facebook.com/story.php?id=1': PlatformType.facebook,
      'https://fb.watch/abc123/': PlatformType.facebook,
      // YouTube incl. short domain and subdomains
      'https://www.youtube.com/watch?v=abc': PlatformType.youtube,
      'https://m.youtube.com/watch?v=abc': PlatformType.youtube,
      'https://music.youtube.com/watch?v=abc': PlatformType.youtube,
      'https://youtu.be/abc123': PlatformType.youtube,
      'https://www.youtube.com/shorts/abc123': PlatformType.youtube,
      // X / Twitter
      'https://x.com/user/status/123': PlatformType.x,
      'https://twitter.com/user/status/123': PlatformType.x,
      'https://mobile.twitter.com/user/status/123': PlatformType.x,
      // Pinterest incl. short + country domains
      'https://www.pinterest.com/pin/123/': PlatformType.pinterest,
      'https://pin.it/abc123': PlatformType.pinterest,
      'https://www.pinterest.co.uk/pin/123/': PlatformType.pinterest,
      'https://pinterest.de/pin/123/': PlatformType.pinterest,
      // Reddit
      'https://www.reddit.com/r/videos/comments/abc/': PlatformType.reddit,
      'https://old.reddit.com/r/videos/': PlatformType.reddit,
      'https://redd.it/abc123': PlatformType.reddit,
      // Vimeo
      'https://vimeo.com/123456789': PlatformType.vimeo,
      'https://player.vimeo.com/video/123': PlatformType.vimeo,
      // Dailymotion
      'https://www.dailymotion.com/video/x123': PlatformType.dailymotion,
      'https://dai.ly/x123': PlatformType.dailymotion,
      // Twitch
      'https://www.twitch.tv/videos/123': PlatformType.twitch,
      'https://clips.twitch.tv/SomeClip': PlatformType.twitch,
      // SoundCloud
      'https://soundcloud.com/artist/track': PlatformType.soundcloud,
      'https://on.soundcloud.com/abc123': PlatformType.soundcloud,
      // Telegram
      'https://t.me/channel/123': PlatformType.telegram,
      'https://telegram.me/channel': PlatformType.telegram,
      // Threads
      'https://www.threads.net/@user/post/abc': PlatformType.threads,
      'https://www.threads.com/@user/post/abc': PlatformType.threads,
      // Direct media files
      'https://example.com/videos/my-video.mp4': PlatformType.directUrl,
      'https://cdn.example.org/a/b/movie.webm?token=xyz':
          PlatformType.directUrl,
      'http://files.example.net/song.mp3': PlatformType.directUrl,
      'https://example.com/audio.m4a': PlatformType.directUrl,
      'https://example.com/clip.mov': PlatformType.directUrl,
      'https://example.com/movie.mkv': PlatformType.directUrl,
      'https://example.com/voice.wav': PlatformType.directUrl,
      // Unknown
      'https://example.com/article/about-videos': PlatformType.unknown,
      'https://example.com/page.html': PlatformType.unknown,
      'https://news.example.org/story': PlatformType.unknown,
    };

    cases.forEach((url, expected) {
      test('$url -> ${expected.name}', () {
        expect(UrlValidator.detectPlatform(url), expected);
      });
    });

    test('platform domain wins over media extension', () {
      expect(
        UrlValidator.detectPlatform('https://www.youtube.com/video.mp4'),
        PlatformType.youtube,
      );
    });

    test('platform CDN stream URLs are not treated as direct downloads', () {
      expect(
        UrlValidator.detectPlatform(
            'https://rr1---sn-abc.googlevideo.com/videoplayback?id=1'),
        PlatformType.youtube,
      );
      expect(
        UrlValidator.detectPlatform(
            'https://scontent.cdninstagram.com/v/video.mp4'),
        PlatformType.instagram,
      );
      expect(
        UrlValidator.detectPlatform('https://video.fbcdn.net/v/clip.mp4'),
        PlatformType.facebook,
      );
    });

    test('lookalike domains do not match', () {
      expect(
        UrlValidator.detectPlatform('https://youtube.com.evil.example/watch'),
        PlatformType.unknown,
      );
      expect(
        UrlValidator.detectPlatform('https://notyoutube.com/watch'),
        PlatformType.unknown,
      );
      expect(
        UrlValidator.detectPlatform('https://example.com/youtube.com/a'),
        PlatformType.unknown,
      );
    });

    test('scheme-less detection still works', () {
      expect(UrlValidator.detectPlatform('youtu.be/abc123'),
          PlatformType.youtube);
      expect(UrlValidator.detectPlatform('www.tiktok.com/@u/video/1'),
          PlatformType.tiktok);
    });

    test('garbage is unknown', () {
      expect(UrlValidator.detectPlatform(''), PlatformType.unknown);
      expect(UrlValidator.detectPlatform('hello world'), PlatformType.unknown);
    });
  });
}
