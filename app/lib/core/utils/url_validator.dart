import '../../domain/entities/platform_type.dart';

/// URL validation and platform detection.
///
/// Matching is by registrable domain including subdomains (so `m.youtube.com`,
/// `vm.tiktok.com`, `clips.twitch.tv` all match) plus known short-link
/// domains (`youtu.be`, `fb.watch`, `t.me`, `pin.it`, `dai.ly`, …).
///
/// Known platform CDN domains (e.g. `googlevideo.com`, `fbcdn.net`,
/// `cdninstagram.com`) are classified as their platform, **not** as
/// [PlatformType.directUrl]: a raw CDN stream URL copied out of a platform
/// that prohibits third-party downloading does not become an authorised
/// download just because it ends in `.mp4`.
class UrlValidator {
  UrlValidator._();

  /// Extracts the first http(s) URL from shared text (share sheets often
  /// include a caption around the link). Returns null when none is found.
  static String? extractFirstUrl(String text) {
    final match = RegExp(r'https?://[^\s]+').firstMatch(text);
    if (match == null) return null;
    var url = match.group(0)!;
    // Trim trailing punctuation that is not part of the URL.
    url = url.replaceAll(RegExp(r'[\.,;:!?\]\)\}]+$'), '');
    return url;
  }

  /// Extensions treated as direct media files when the host is not a known
  /// platform (or platform CDN) domain.
  static const Set<String> directMediaExtensions = {
    'mp4',
    'webm',
    'mp3',
    'm4a',
    'wav',
    'mov',
    'mkv',
  };

  static const Map<PlatformType, List<String>> _platformDomains = {
    PlatformType.tiktok: [
      'tiktok.com',
      'tiktokcdn.com',
      'tiktokcdn-us.com',
      'tiktokv.com',
    ],
    PlatformType.instagram: [
      'instagram.com',
      'instagr.am',
      'cdninstagram.com',
    ],
    PlatformType.facebook: [
      'facebook.com',
      'fb.watch',
      'fb.com',
      'fbcdn.net',
    ],
    PlatformType.youtube: [
      'youtube.com',
      'youtu.be',
      'youtube-nocookie.com',
      'googlevideo.com',
      'ytimg.com',
    ],
    PlatformType.x: [
      'x.com',
      'twitter.com',
      't.co',
      'twimg.com',
    ],
    PlatformType.pinterest: [
      'pinterest.com',
      'pin.it',
      'pinimg.com',
      // Country domains (pinterest.co.uk, pinterest.de, …) handled by regex.
    ],
    PlatformType.reddit: [
      'reddit.com',
      'redd.it',
      'redditmedia.com',
      'redditstatic.com',
    ],
    PlatformType.vimeo: [
      'vimeo.com',
      'vimeocdn.com',
    ],
    PlatformType.dailymotion: [
      'dailymotion.com',
      'dai.ly',
      'dmcdn.net',
    ],
    PlatformType.twitch: [
      'twitch.tv',
      'jtvnw.net',
    ],
    PlatformType.soundcloud: [
      'soundcloud.com',
      'sndcdn.com',
    ],
    PlatformType.telegram: [
      't.me',
      'telegram.me',
      'telegram.org',
      'telesco.pe',
    ],
    PlatformType.threads: [
      'threads.net',
      'threads.com',
    ],
  };

  static final RegExp _pinterestCountryDomain =
      RegExp(r'(^|\.)pinterest\.[a-z]{2,}(\.[a-z]{2})?$');

  /// True only for absolute `http://`/`https://` URLs with a plausible host
  /// (a dotted domain, `localhost`, or an IP address) and no whitespace.
  static bool isValidHttpUrl(String s) {
    final trimmed = s.trim();
    if (trimmed.isEmpty || trimmed.contains(RegExp(r'\s'))) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return false;
    if (host == 'localhost') return true;
    // IPv4 / IPv6 literal.
    if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host)) return true;
    if (host.contains(':')) return true; // IPv6 literal (brackets stripped).
    // Dotted domain with a non-numeric TLD of at least 2 characters.
    return RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$').hasMatch(host);
  }

  /// Detects the platform for [url]. Accepts URLs with or without a scheme
  /// for detection purposes (validation is [isValidHttpUrl]'s job).
  /// Returns [PlatformType.unknown] when nothing matches.
  static PlatformType detectPlatform(String url) {
    final uri = _parseLoose(url);
    if (uri == null) return PlatformType.unknown;
    final host = uri.host.toLowerCase();
    if (host.isEmpty) return PlatformType.unknown;

    for (final entry in _platformDomains.entries) {
      for (final domain in entry.value) {
        if (host == domain || host.endsWith('.$domain')) {
          return entry.key;
        }
      }
    }
    if (_pinterestCountryDomain.hasMatch(host)) {
      return PlatformType.pinterest;
    }

    final ext = fileExtension(uri.path);
    if (ext != null && directMediaExtensions.contains(ext)) {
      return PlatformType.directUrl;
    }
    return PlatformType.unknown;
  }

  /// Lower-case file extension of a URL path (query/fragment ignored),
  /// or null when there is none.
  static String? fileExtension(String path) {
    final segment = path.split('/').last;
    final dot = segment.lastIndexOf('.');
    if (dot <= 0 || dot == segment.length - 1) return null;
    final ext = segment.substring(dot + 1).toLowerCase();
    if (!RegExp(r'^[a-z0-9]{1,8}$').hasMatch(ext)) return null;
    return ext;
  }

  static Uri? _parseLoose(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;
    var uri = Uri.tryParse(trimmed);
    if (uri != null && uri.host.isNotEmpty) return uri;
    // Scheme-less input like "www.youtube.com/watch?v=…" or "youtu.be/abc".
    uri = Uri.tryParse('https://$trimmed');
    if (uri != null && uri.host.contains('.')) return uri;
    return null;
  }
}
