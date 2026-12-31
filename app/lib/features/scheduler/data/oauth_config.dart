import '../domain/social_platform.dart';

/// Official-OAuth configuration, supplied at build time, e.g.
/// `flutter run --dart-define=FB_CLIENT_ID=... --dart-define=OAUTH_REDIRECT_URI=https://your-backend.example/oauth/callback`
///
/// Honest state of play: the authorize URLs below are the real official
/// endpoints, but exchanging the returned code for tokens requires a
/// backend endpoint (client secrets must never ship in the app).
/// `../../backend` exists but has no OAuth token-exchange endpoint yet,
/// so no account can honestly be marked "connected" today.
class OAuthConfig {
  OAuthConfig._();

  static const _fb = String.fromEnvironment('FB_CLIENT_ID');
  static const _ig = String.fromEnvironment('IG_CLIENT_ID');
  static const _x = String.fromEnvironment('X_CLIENT_ID');
  static const _tiktok = String.fromEnvironment('TIKTOK_CLIENT_KEY');
  static const _yt = String.fromEnvironment('YT_CLIENT_ID');
  static const _linkedin = String.fromEnvironment('LINKEDIN_CLIENT_ID');
  static const _telegramBot = String.fromEnvironment('TELEGRAM_BOT_USERNAME');
  static const _threads = String.fromEnvironment('THREADS_CLIENT_ID');

  /// Must exactly match a redirect URI registered in the developer app.
  static const redirectUri = String.fromEnvironment(
    'OAUTH_REDIRECT_URI',
    defaultValue: 'https://example.invalid/oauth/callback',
  );

  static String clientIdFor(SocialPlatform platform) => switch (platform) {
        SocialPlatform.facebook => _fb,
        SocialPlatform.instagram => _ig,
        SocialPlatform.x => _x,
        SocialPlatform.tiktok => _tiktok,
        SocialPlatform.youtube => _yt,
        SocialPlatform.linkedin => _linkedin,
        SocialPlatform.telegram => _telegramBot,
        SocialPlatform.threads => _threads,
      };

  static bool isConfigured(SocialPlatform platform) =>
      clientIdFor(platform).isNotEmpty;

  /// The platform's official OAuth authorize URL, or null when no
  /// client id is configured (or the platform has no OAuth posting
  /// flow — Telegram uses a bot created via BotFather instead).
  static Uri? authorizeUrl(SocialPlatform platform, {String state = ''}) {
    final id = clientIdFor(platform);
    if (id.isEmpty) return null;
    final redirect = Uri.encodeQueryComponent(redirectUri);
    final encId = Uri.encodeQueryComponent(id);
    final encState = Uri.encodeQueryComponent(state);
    final url = switch (platform) {
      SocialPlatform.facebook =>
        'https://www.facebook.com/v21.0/dialog/oauth?client_id=$encId'
            '&redirect_uri=$redirect&response_type=code&state=$encState'
            '&scope=pages_manage_posts,pages_read_engagement',
      SocialPlatform.instagram =>
        'https://www.instagram.com/oauth/authorize?client_id=$encId'
            '&redirect_uri=$redirect&response_type=code&state=$encState'
            '&scope=instagram_business_basic,instagram_business_content_publish',
      // X uses OAuth 2.0 with PKCE; the challenge below is a placeholder
      // that the future backend flow must generate/verify properly.
      SocialPlatform.x => 'https://twitter.com/i/oauth2/authorize'
            '?response_type=code&client_id=$encId&redirect_uri=$redirect'
            '&scope=tweet.write%20users.read%20offline.access&state=$encState'
            '&code_challenge=challenge&code_challenge_method=plain',
      SocialPlatform.tiktok =>
        'https://www.tiktok.com/v2/auth/authorize/?client_key=$encId'
            '&scope=user.info.basic,video.publish&response_type=code'
            '&redirect_uri=$redirect&state=$encState',
      SocialPlatform.youtube =>
        'https://accounts.google.com/o/oauth2/v2/auth?client_id=$encId'
            '&redirect_uri=$redirect&response_type=code&state=$encState'
            '&access_type=offline'
            '&scope=https%3A%2F%2Fwww.googleapis.com%2Fauth%2Fyoutube.upload',
      SocialPlatform.linkedin =>
        'https://www.linkedin.com/oauth/v2/authorization?response_type=code'
            '&client_id=$encId&redirect_uri=$redirect&state=$encState'
            '&scope=w_member_social',
      SocialPlatform.telegram => null,
      SocialPlatform.threads =>
        'https://threads.net/oauth/authorize?client_id=$encId'
            '&redirect_uri=$redirect&response_type=code&state=$encState'
            '&scope=threads_basic,threads_content_publish',
    };
    return url == null ? null : Uri.parse(url);
  }
}
