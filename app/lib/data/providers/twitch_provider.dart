import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class TwitchProvider extends LimitationProvider {
  const TwitchProvider();

  @override
  PlatformType get platform => PlatformType.twitch;

  @override
  String get officialGuidance =>
      'Watch VODs and clips in the Twitch app, or share the link. If '
      'this is your own broadcast, export it from your Twitch Creator '
      'Dashboard (Content → Video Producer → ⋮ → Export/Download) — '
      'Twitch can also send your VOD to YouTube. An authorised direct '
      'file link to your exported video can be pasted into this app.';
}
