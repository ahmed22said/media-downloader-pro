import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class DailymotionProvider extends LimitationProvider {
  const DailymotionProvider();

  @override
  PlatformType get platform => PlatformType.dailymotion;

  @override
  String get officialGuidance =>
      'Watch or share the video through Dailymotion\'s own player and '
      'share options. If you uploaded the video, manage and export your '
      'original files from your Dailymotion partner/studio account; an '
      'authorised direct file link can then be pasted into this app.';
}
