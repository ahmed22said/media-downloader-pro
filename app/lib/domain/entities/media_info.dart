import 'platform_type.dart';

/// A single downloadable representation of a piece of media.
///
/// [downloadUrl] must be a URL the user is authorised to download from
/// (e.g. a direct media file they own or have permission to save). This app
/// never fabricates format URLs extracted from platforms that prohibit
/// third-party downloading.
class MediaFormat {
  final String id;
  final String label;

  /// File container/extension without a dot, e.g. `mp4`, `mp3`, `webm`.
  final String container;
  final int? width;
  final int? height;
  final int? bitrateKbps;
  final int? sizeBytes;
  final bool isAudioOnly;
  final String downloadUrl;

  const MediaFormat({
    required this.id,
    required this.label,
    required this.container,
    this.width,
    this.height,
    this.bitrateKbps,
    this.sizeBytes,
    this.isAudioOnly = false,
    required this.downloadUrl,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaFormat &&
          id == other.id &&
          label == other.label &&
          container == other.container &&
          width == other.width &&
          height == other.height &&
          bitrateKbps == other.bitrateKbps &&
          sizeBytes == other.sizeBytes &&
          isAudioOnly == other.isAudioOnly &&
          downloadUrl == other.downloadUrl;

  @override
  int get hashCode => Object.hash(id, label, container, width, height,
      bitrateKbps, sizeBytes, isAudioOnly, downloadUrl);

  @override
  String toString() => 'MediaFormat($id, $label, $container)';
}

/// Metadata about a piece of media identified from a URL.
class MediaInfo {
  final String id;
  final String title;
  final String sourceUrl;
  final String? thumbnailUrl;
  final Duration? duration;
  final List<MediaFormat> formats;
  final PlatformType platform;

  const MediaInfo({
    required this.id,
    required this.title,
    required this.sourceUrl,
    this.thumbnailUrl,
    this.duration,
    required this.formats,
    required this.platform,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaInfo &&
          id == other.id &&
          title == other.title &&
          sourceUrl == other.sourceUrl &&
          thumbnailUrl == other.thumbnailUrl &&
          duration == other.duration &&
          platform == other.platform &&
          _listEquals(formats, other.formats);

  @override
  int get hashCode => Object.hash(id, title, sourceUrl, thumbnailUrl,
      duration, platform, Object.hashAll(formats));

  @override
  String toString() => 'MediaInfo($id, $title, ${platform.label})';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
