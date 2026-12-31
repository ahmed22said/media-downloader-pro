import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class PinterestProvider extends LimitationProvider {
  const PinterestProvider();

  @override
  PlatformType get platform => PlatformType.pinterest;

  @override
  String get officialGuidance =>
      'Save the Pin to one of your boards in the Pinterest app to keep '
      'it, or use Share to send the link. If the Pin links to the '
      'creator\'s own website, visit that site — the creator may offer '
      'the original file there, and a direct file link from their site '
      'can be pasted into this app.';
}
