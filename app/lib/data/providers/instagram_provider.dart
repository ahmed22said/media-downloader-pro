import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class InstagramProvider extends LimitationProvider {
  const InstagramProvider();

  @override
  PlatformType get platform => PlatformType.instagram;

  @override
  String get officialGuidance =>
      'Use Instagram\'s built-in options: tap the bookmark icon to save '
      'the post to a collection, or use Share to send it to someone. '
      'For your own content, you can request a copy of your data in '
      'Instagram Settings → Accounts Centre → Your information and '
      'permissions → Download your information.';
}
