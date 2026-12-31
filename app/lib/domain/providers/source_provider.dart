import '../entities/platform_type.dart';
import '../repositories/media_repository.dart';

/// Analyses URLs for one platform.
///
/// Implementations must only return [AnalysisSuccess] for genuinely
/// authorised download routes. Platforms that prohibit third-party
/// downloading return [AnalysisLimitation] — never scraped/extracted
/// stream URLs, and never fabricated formats.
abstract interface class SourceProvider {
  PlatformType get platform;
  Future<AnalysisResult> analyze(Uri url);
}
