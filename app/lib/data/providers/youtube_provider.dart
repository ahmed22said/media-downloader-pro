import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class YouTubeProvider extends LimitationProvider {
  const YouTubeProvider();

  @override
  PlatformType get platform => PlatformType.youtube;

  @override
  String get officialGuidance =>
      'Use YouTube\'s own offline feature: with YouTube Premium you can '
      'download videos for offline viewing inside the YouTube app. '
      'If this is your own video, download the original file from '
      'YouTube Studio (Content → ⋮ → Download), then you can open that '
      'file directly. Sharing the link from the YouTube app also works '
      'for sending it to other people.';
}
