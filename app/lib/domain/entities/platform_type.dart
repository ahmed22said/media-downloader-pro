/// Platforms the app can recognise from a pasted URL.
///
/// Recognition does **not** imply download support. Most of these platforms
/// do not authorise third-party downloading; their providers return an
/// `AnalysisLimitation` with official save/share/export guidance instead.
/// Only [PlatformType.directUrl] (a direct media-file URL the user is
/// authorised to download) is actually downloaded by this app.
enum PlatformType {
  tiktok,
  instagram,
  facebook,
  youtube,
  x,
  pinterest,
  reddit,
  vimeo,
  dailymotion,
  twitch,
  soundcloud,
  telegram,
  threads,
  directUrl,
  unknown,
}

extension PlatformTypeLabel on PlatformType {
  /// Human-readable label for UI display.
  String get label {
    switch (this) {
      case PlatformType.tiktok:
        return 'TikTok';
      case PlatformType.instagram:
        return 'Instagram';
      case PlatformType.facebook:
        return 'Facebook';
      case PlatformType.youtube:
        return 'YouTube';
      case PlatformType.x:
        return 'X';
      case PlatformType.pinterest:
        return 'Pinterest';
      case PlatformType.reddit:
        return 'Reddit';
      case PlatformType.vimeo:
        return 'Vimeo';
      case PlatformType.dailymotion:
        return 'Dailymotion';
      case PlatformType.twitch:
        return 'Twitch';
      case PlatformType.soundcloud:
        return 'SoundCloud';
      case PlatformType.telegram:
        return 'Telegram';
      case PlatformType.threads:
        return 'Threads';
      case PlatformType.directUrl:
        return 'Direct URL';
      case PlatformType.unknown:
        return 'Unknown';
    }
  }

  /// Whether this app can actually download from this platform through an
  /// authorised route. Currently only direct media-file URLs qualify.
  bool get supportsAuthorizedDownload => this == PlatformType.directUrl;
}
