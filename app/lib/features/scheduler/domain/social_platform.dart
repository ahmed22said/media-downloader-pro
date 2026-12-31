/// Social platforms the scheduler can target.
///
/// Publishing is reminder + share-sheet based until the user registers
/// official developer apps and a backend token-exchange endpoint exists.
/// Nothing in this module fakes a connection or an API post.
enum SocialPlatform {
  facebook,
  instagram,
  x,
  tiktok,
  youtube,
  linkedin,
  telegram,
  threads;

  String get displayName => switch (this) {
        SocialPlatform.facebook => 'Facebook',
        SocialPlatform.instagram => 'Instagram',
        SocialPlatform.x => 'X',
        SocialPlatform.tiktok => 'TikTok',
        SocialPlatform.youtube => 'YouTube',
        SocialPlatform.linkedin => 'LinkedIn',
        SocialPlatform.telegram => 'Telegram',
        SocialPlatform.threads => 'Threads',
      };

  /// Real, published caption/text limits (characters). Where a platform
  /// has different limits per surface, the conservative media-caption
  /// limit is used and explained in [limitNoteEn]/[limitNoteAr].
  int get captionLimit => switch (this) {
        SocialPlatform.facebook => 63206,
        SocialPlatform.instagram => 2200,
        SocialPlatform.x => 280,
        SocialPlatform.tiktok => 2200,
        // Caption is treated as the video description (5000). The title
        // has its own 100-char limit, noted in the UI.
        SocialPlatform.youtube => 5000,
        SocialPlatform.linkedin => 3000,
        // Media caption limit; text-only messages allow 4096.
        SocialPlatform.telegram => 1024,
        SocialPlatform.threads => 500,
      };

  String? get limitNoteEn => switch (this) {
        SocialPlatform.youtube =>
          'Treated as the video description (5,000). The title is limited to 100 characters separately.',
        SocialPlatform.telegram =>
          'Media caption limit. Text-only messages allow 4,096 characters.',
        SocialPlatform.x =>
          'Standard accounts. Premium accounts allow longer posts.',
        _ => null,
      };

  String? get limitNoteAr => switch (this) {
        SocialPlatform.youtube =>
          'يُعامل كوصف للفيديو (5000). العنوان له حد منفصل 100 حرف.',
        SocialPlatform.telegram =>
          'حد التعليق على الوسائط. الرسائل النصية فقط تسمح بـ 4096 حرفًا.',
        SocialPlatform.x => 'للحسابات العادية. حسابات Premium تسمح بمنشورات أطول.',
        _ => null,
      };

  /// `--dart-define` name that carries this platform's OAuth client id.
  String get clientIdDefine => switch (this) {
        SocialPlatform.facebook => 'FB_CLIENT_ID',
        SocialPlatform.instagram => 'IG_CLIENT_ID',
        SocialPlatform.x => 'X_CLIENT_ID',
        SocialPlatform.tiktok => 'TIKTOK_CLIENT_KEY',
        SocialPlatform.youtube => 'YT_CLIENT_ID',
        SocialPlatform.linkedin => 'LINKEDIN_CLIENT_ID',
        SocialPlatform.telegram => 'TELEGRAM_BOT_USERNAME',
        SocialPlatform.threads => 'THREADS_CLIENT_ID',
      };

  /// Where the user registers a developer app for this platform.
  String get developerPortal => switch (this) {
        SocialPlatform.facebook => 'developers.facebook.com',
        SocialPlatform.instagram => 'developers.facebook.com (Instagram API)',
        SocialPlatform.x => 'developer.x.com',
        SocialPlatform.tiktok => 'developers.tiktok.com',
        SocialPlatform.youtube => 'console.cloud.google.com (YouTube Data API v3)',
        SocialPlatform.linkedin => 'developer.linkedin.com',
        SocialPlatform.telegram => 'BotFather in Telegram (bot, no OAuth)',
        SocialPlatform.threads => 'developers.facebook.com (Threads API)',
      };

  static SocialPlatform? fromName(String? name) {
    for (final p in SocialPlatform.values) {
      if (p.name == name) return p;
    }
    return null;
  }
}

enum ConnectionStatus {
  /// No developer app configured for this platform.
  notConnected,

  /// A client id was provided via --dart-define, so the OAuth authorize
  /// URL can be opened. This is NOT a connected account: the token
  /// exchange needs a backend endpoint that is not implemented yet.
  oauthConfigured,

  /// Reserved for a real, verified official-API connection. No code in
  /// this module sets this today, on purpose.
  connected,
}
