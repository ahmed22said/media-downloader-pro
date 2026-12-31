import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class RedditProvider extends LimitationProvider {
  const RedditProvider();

  @override
  PlatformType get platform => PlatformType.reddit;

  @override
  String get officialGuidance =>
      'Save the post in the Reddit app (bookmark icon) to find it later, '
      'or share the link. If you are the author, your uploaded media is '
      'available through your Reddit account data request, and a direct '
      'file link to media you own can be pasted into this app.';
}
