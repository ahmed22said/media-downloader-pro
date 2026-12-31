/// User-configurable download behaviour, persisted by
/// `DownloadRepositoryImpl` in shared_preferences.
class DownloadSettings {
  /// Maximum simultaneous downloads (queue processes FIFO beyond this).
  final int maxConcurrent;

  /// When true, downloads only start/resume on a verified Wi-Fi connection.
  /// See `ConnectivityChecker` for how Wi-Fi is (and is not) detected with
  /// the current dependency set.
  final bool wifiOnly;

  /// Hard size guard: downloads whose known/observed size exceeds this are
  /// aborted and marked failed instead of filling the device.
  final int maxFileSizeBytes;

  const DownloadSettings({
    this.maxConcurrent = 2,
    this.wifiOnly = false,
    this.maxFileSizeBytes = 2 * 1024 * 1024 * 1024, // 2 GiB
  });

  DownloadSettings copyWith({
    int? maxConcurrent,
    bool? wifiOnly,
    int? maxFileSizeBytes,
  }) {
    return DownloadSettings(
      maxConcurrent: (maxConcurrent ?? this.maxConcurrent).clamp(1, 8).toInt(),
      wifiOnly: wifiOnly ?? this.wifiOnly,
      maxFileSizeBytes: maxFileSizeBytes ?? this.maxFileSizeBytes,
    );
  }

  Map<String, dynamic> toJson() => {
        'maxConcurrent': maxConcurrent,
        'wifiOnly': wifiOnly,
        'maxFileSizeBytes': maxFileSizeBytes,
      };

  factory DownloadSettings.fromJson(Map<String, dynamic> json) {
    return DownloadSettings(
      maxConcurrent: (json['maxConcurrent'] as num?)?.toInt() ?? 2,
      wifiOnly: json['wifiOnly'] as bool? ?? false,
      maxFileSizeBytes:
          (json['maxFileSizeBytes'] as num?)?.toInt() ?? 2 * 1024 * 1024 * 1024,
    ).copyWith(); // re-clamps maxConcurrent
  }
}
