import '../../domain/entities/platform_type.dart';
import '../../domain/providers/source_provider.dart';
import '../../domain/repositories/media_repository.dart';

/// Base class for platforms that do not authorise third-party downloading.
///
/// These providers deliberately do **not** scrape pages, call undocumented
/// APIs, or extract stream URLs — doing so would violate the platforms'
/// terms and, for login/DRM-protected content, the law in many places.
/// Instead they explain the limitation and point to the official
/// save/share/export route. If the user owns the content and can obtain a
/// direct file URL through an authorised route (e.g. a Vimeo download link
/// the owner enabled, or their own server), pasting that direct URL is
/// handled by `DirectUrlProvider`.
abstract class LimitationProvider implements SourceProvider {
  const LimitationProvider();

  @override
  PlatformType get platform;

  /// Why downloading here is not supported.
  String get message =>
      'Third-party downloading from ${platform.label} is not authorized by '
      '${platform.label}, so this app cannot download this link.';

  /// The official way to save/share/export the content.
  String get officialGuidance;

  @override
  Future<AnalysisResult> analyze(Uri url) async {
    return AnalysisLimitation(
      platform: platform,
      message: message,
      officialGuidance: officialGuidance,
    );
  }
}
