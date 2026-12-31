import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class SoundCloudProvider extends LimitationProvider {
  const SoundCloudProvider();

  @override
  PlatformType get platform => PlatformType.soundcloud;

  @override
  String get officialGuidance =>
      'If the artist enabled downloads, a Download button appears on the '
      'track page on SoundCloud — use that. Otherwise listen offline '
      'with SoundCloud Go in the official app, or like/repost the track '
      'to keep it in your library. Your own uploads can be downloaded '
      'from your SoundCloud account; an authorised direct file link can '
      'be pasted into this app.';
}
