import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class VimeoProvider extends LimitationProvider {
  const VimeoProvider();

  @override
  PlatformType get platform => PlatformType.vimeo;

  @override
  String get officialGuidance =>
      'If the video owner enabled downloads, a Download button appears '
      'below the player on Vimeo — use that to get the file. If you own '
      'the video, download it from your Vimeo library / video settings. '
      'Once you have an authorised direct file link, you can paste it '
      'into this app and it will download it.';
}
