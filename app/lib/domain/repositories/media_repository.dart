import '../entities/media_info.dart';
import '../entities/platform_type.dart';

/// Result of analysing a pasted URL.
///
/// Exactly one of:
/// * [AnalysisSuccess] — an authorised download route exists and real
///   formats were obtained.
/// * [AnalysisLimitation] — the platform is recognised but third-party
///   downloading is not authorised there; [AnalysisLimitation.officialGuidance]
///   explains the official save/share/export route.
/// * [AnalysisError] — the URL is invalid, unreachable, or not media.
sealed class AnalysisResult {
  const AnalysisResult();
}

class AnalysisSuccess extends AnalysisResult {
  final MediaInfo media;
  const AnalysisSuccess(this.media);
}

class AnalysisLimitation extends AnalysisResult {
  final PlatformType platform;
  final String message;
  final String officialGuidance;
  const AnalysisLimitation({
    required this.platform,
    required this.message,
    required this.officialGuidance,
  });
}

class AnalysisError extends AnalysisResult {
  final String message;
  const AnalysisError(this.message);
}

abstract class MediaRepository {
  Future<AnalysisResult> analyze(String url);
}
