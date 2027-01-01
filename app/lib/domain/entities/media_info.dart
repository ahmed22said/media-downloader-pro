import 'platform_type.dart';

/// A single downloadable representation of a piece of media.
///
/// When [formatSelector] is null the file is fetched straight over HTTP from
/// [downloadUrl] (direct media links). When it is set, [downloadUrl] is the
/// page the media lives on and the on-device engine (yt-dlp) resolves it with
/// that format selector; [extractAudio] / [audioFormat] ask it to convert the
/// result to an audio file with the bundled FFmpeg.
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

  /// yt-dlp format selector; null means a plain HTTP download of
  /// [downloadUrl].
  final String? formatSelector;

  /// Convert the downloaded media to audio with the bundled FFmpeg.
  final bool extractAudio;

  /// Target container for [extractAudio], e.g. `m4a` or `mp3`.
  final String? audioFormat;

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
    this.formatSelector,
    this.extractAudio = false,
    this.audioFormat,
  });

  /// True when the on-device engine, not a plain HTTP fetch, does the work.
  bool get usesOnDeviceEngine => formatSelector != null;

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
          downloadUrl == other.downloadUrl &&
          formatSelector == other.formatSelector &&
          extractAudio == other.extractAudio &&
          audioFormat == other.audioFormat;

  @override
  int get hashCode => Object.hash(
    id,
    label,
    container,
    width,
    height,
    bitrateKbps,
    sizeBytes,
    isAudioOnly,
    downloadUrl,
    formatSelector,
    extractAudio,
    audioFormat,
  );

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

  /// Name of the site as the extractor reports it (e.g. `TikTok`, `youtube`),
  /// shown instead of [platform]'s label when the site is not one of the
  /// platforms this app knows by name.
  final String? sourceLabel;

  const MediaInfo({
    required this.id,
    required this.title,
    required this.sourceUrl,
    this.thumbnailUrl,
    this.duration,
    required this.formats,
    required this.platform,
    this.sourceLabel,
  });

  /// What the UI shows as the source chip.
  String get displaySource {
    final label = sourceLabel?.trim();
    if (label != null && label.isNotEmpty) return label;
    return platform.label;
  }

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
          sourceLabel == other.sourceLabel &&
          _listEquals(formats, other.formats);

  @override
  int get hashCode => Object.hash(
    id,
    title,
    sourceUrl,
    thumbnailUrl,
    duration,
    platform,
    sourceLabel,
    Object.hashAll(formats),
  );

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
