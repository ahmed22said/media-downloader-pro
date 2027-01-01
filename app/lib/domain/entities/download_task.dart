enum DownloadStatus { queued, downloading, paused, completed, failed, canceled }

const Object _undefined = Object();

/// A download job and its persisted state.
///
/// [downloadUrl], [formatLabel] and [container] are stored in addition to
/// the display fields so a paused/interrupted download can genuinely resume
/// after an app restart (the source page URL alone is not enough).
class DownloadTask {
  final String id;
  final String title;
  final String sourceUrl;
  final DownloadStatus status;

  /// 0.0–1.0, computed from real bytes received. 0 when total is unknown.
  final double progress;
  final int downloadedBytes;
  final int? totalBytes;

  /// Rolling-window throughput in bytes/second; 0 when not downloading.
  final double speedBytesPerSec;
  final Duration? eta;

  /// Final destination path (the in-progress file is `'$filePath.part'`).
  final String? filePath;
  final String? errorMessage;
  final DateTime createdAt;
  final bool isFavorite;

  /// Direct file URL being downloaded; required for resume/retry.
  final String? downloadUrl;
  final String? formatLabel;
  final String? container;

  /// yt-dlp format selector. When set, the download runs on the on-device
  /// engine instead of a plain HTTP fetch of [downloadUrl].
  final String? formatSelector;

  /// Convert to audio with the bundled FFmpeg after downloading.
  final bool extractAudio;

  /// Target container for [extractAudio] (e.g. `mp3`, `m4a`).
  final String? audioFormat;

  /// The user explicitly allowed this download on mobile data even though
  /// the Wi-Fi-only setting is on.
  final bool allowMetered;

  const DownloadTask({
    required this.id,
    required this.title,
    required this.sourceUrl,
    required this.status,
    this.progress = 0,
    this.downloadedBytes = 0,
    this.totalBytes,
    this.speedBytesPerSec = 0,
    this.eta,
    this.filePath,
    this.errorMessage,
    required this.createdAt,
    this.isFavorite = false,
    this.downloadUrl,
    this.formatLabel,
    this.container,
    this.formatSelector,
    this.extractAudio = false,
    this.audioFormat,
    this.allowMetered = false,
  });

  bool get isActive =>
      status == DownloadStatus.queued || status == DownloadStatus.downloading;

  bool get isTerminal =>
      status == DownloadStatus.completed ||
      status == DownloadStatus.failed ||
      status == DownloadStatus.canceled;

  DownloadTask copyWith({
    String? id,
    String? title,
    String? sourceUrl,
    DownloadStatus? status,
    double? progress,
    int? downloadedBytes,
    Object? totalBytes = _undefined,
    double? speedBytesPerSec,
    Object? eta = _undefined,
    Object? filePath = _undefined,
    Object? errorMessage = _undefined,
    DateTime? createdAt,
    bool? isFavorite,
    Object? downloadUrl = _undefined,
    Object? formatLabel = _undefined,
    Object? container = _undefined,
    Object? formatSelector = _undefined,
    bool? extractAudio,
    Object? audioFormat = _undefined,
    bool? allowMetered,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      title: title ?? this.title,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      totalBytes: identical(totalBytes, _undefined)
          ? this.totalBytes
          : totalBytes as int?,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      eta: identical(eta, _undefined) ? this.eta : eta as Duration?,
      filePath: identical(filePath, _undefined)
          ? this.filePath
          : filePath as String?,
      errorMessage: identical(errorMessage, _undefined)
          ? this.errorMessage
          : errorMessage as String?,
      createdAt: createdAt ?? this.createdAt,
      isFavorite: isFavorite ?? this.isFavorite,
      downloadUrl: identical(downloadUrl, _undefined)
          ? this.downloadUrl
          : downloadUrl as String?,
      formatLabel: identical(formatLabel, _undefined)
          ? this.formatLabel
          : formatLabel as String?,
      container: identical(container, _undefined)
          ? this.container
          : container as String?,
      formatSelector: identical(formatSelector, _undefined)
          ? this.formatSelector
          : formatSelector as String?,
      extractAudio: extractAudio ?? this.extractAudio,
      audioFormat: identical(audioFormat, _undefined)
          ? this.audioFormat
          : audioFormat as String?,
      allowMetered: allowMetered ?? this.allowMetered,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'sourceUrl': sourceUrl,
    'status': status.name,
    'progress': progress,
    'downloadedBytes': downloadedBytes,
    'totalBytes': totalBytes,
    'speedBytesPerSec': speedBytesPerSec,
    'etaMs': eta?.inMilliseconds,
    'filePath': filePath,
    'errorMessage': errorMessage,
    'createdAt': createdAt.toIso8601String(),
    'isFavorite': isFavorite,
    'downloadUrl': downloadUrl,
    'formatLabel': formatLabel,
    'container': container,
    'formatSelector': formatSelector,
    'extractAudio': extractAudio,
    'audioFormat': audioFormat,
    'allowMetered': allowMetered,
  };

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    return DownloadTask(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? 'Untitled',
      sourceUrl: (json['sourceUrl'] as String?) ?? '',
      status: DownloadStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => DownloadStatus.failed,
      ),
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      downloadedBytes: (json['downloadedBytes'] as num?)?.toInt() ?? 0,
      totalBytes: (json['totalBytes'] as num?)?.toInt(),
      speedBytesPerSec: (json['speedBytesPerSec'] as num?)?.toDouble() ?? 0,
      eta: json['etaMs'] == null
          ? null
          : Duration(milliseconds: (json['etaMs'] as num).toInt()),
      filePath: json['filePath'] as String?,
      errorMessage: json['errorMessage'] as String?,
      createdAt:
          DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      isFavorite: json['isFavorite'] as bool? ?? false,
      downloadUrl: json['downloadUrl'] as String?,
      formatLabel: json['formatLabel'] as String?,
      container: json['container'] as String?,
      formatSelector: json['formatSelector'] as String?,
      extractAudio: json['extractAudio'] as bool? ?? false,
      audioFormat: json['audioFormat'] as String?,
      allowMetered: json['allowMetered'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadTask &&
          id == other.id &&
          title == other.title &&
          sourceUrl == other.sourceUrl &&
          status == other.status &&
          progress == other.progress &&
          downloadedBytes == other.downloadedBytes &&
          totalBytes == other.totalBytes &&
          speedBytesPerSec == other.speedBytesPerSec &&
          eta == other.eta &&
          filePath == other.filePath &&
          errorMessage == other.errorMessage &&
          createdAt == other.createdAt &&
          isFavorite == other.isFavorite &&
          downloadUrl == other.downloadUrl &&
          formatLabel == other.formatLabel &&
          container == other.container &&
          formatSelector == other.formatSelector &&
          extractAudio == other.extractAudio &&
          audioFormat == other.audioFormat &&
          allowMetered == other.allowMetered;

  @override
  int get hashCode => Object.hash(
    id,
    title,
    sourceUrl,
    status,
    progress,
    downloadedBytes,
    totalBytes,
    speedBytesPerSec,
    eta,
    filePath,
    errorMessage,
    createdAt,
    isFavorite,
    downloadUrl,
    formatLabel,
    container,
    formatSelector,
    extractAudio,
    audioFormat,
    allowMetered,
  );

  @override
  String toString() =>
      'DownloadTask($id, $title, ${status.name}, ${(progress * 100).toStringAsFixed(1)}%)';
}
