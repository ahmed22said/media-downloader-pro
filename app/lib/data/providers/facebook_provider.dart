import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class FacebookProvider extends LimitationProvider {
  const FacebookProvider();

  @override
  PlatformType get platform => PlatformType.facebook;

  @override
  String get officialGuidance =>
      'Use Facebook\'s built-in options: tap ⋯ on the post and choose '
      '"Save video" to watch it later in your Saved items, or Share to '
      'send it to someone. For videos you uploaded, download your '
      'information from Facebook Settings → Your Facebook information → '
      'Download your information.';
}
