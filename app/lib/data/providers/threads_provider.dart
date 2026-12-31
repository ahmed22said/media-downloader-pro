import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class ThreadsProvider extends LimitationProvider {
  const ThreadsProvider();

  @override
  PlatformType get platform => PlatformType.threads;

  @override
  String get officialGuidance =>
      'Use Threads\' built-in options: save the post or share the link '
      'from the Threads app. For your own content, download your '
      'information from Instagram/Threads Settings → Accounts Centre → '
      'Your information and permissions → Download your information.';
}
