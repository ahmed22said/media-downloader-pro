import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class XProvider extends LimitationProvider {
  const XProvider();

  @override
  PlatformType get platform => PlatformType.x;

  @override
  String get officialGuidance =>
      'Use X\'s built-in options: bookmark the post to find it later, or '
      'share the link. For your own posts and media, request your archive '
      'in X Settings → Your account → Download an archive of your data.';
}
