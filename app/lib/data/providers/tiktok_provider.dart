import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class TikTokProvider extends LimitationProvider {
  const TikTokProvider();

  @override
  PlatformType get platform => PlatformType.tiktok;

  @override
  String get officialGuidance =>
      'In the TikTok app, tap Share on the video: if the creator allows '
      'downloads you will see a "Save video" option there. You can also '
      'tap the bookmark to add it to your favourites for offline access '
      'in the app. Videos you posted yourself can be saved from your '
      'profile or downloaded as part of your data export in TikTok '
      'Settings → Account → Download your data.';
}
