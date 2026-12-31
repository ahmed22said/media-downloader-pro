import '../../domain/entities/platform_type.dart';
import 'limitation_provider.dart';

class TelegramProvider extends LimitationProvider {
  const TelegramProvider();

  @override
  PlatformType get platform => PlatformType.telegram;

  @override
  String get officialGuidance =>
      'Open the link in Telegram: media in chats and channels you can '
      'access can be saved directly in the Telegram app (tap the file, '
      'then Save to Downloads/Gallery), and forwarding to your Saved '
      'Messages keeps a copy. This app does not access your Telegram '
      'account or private chats.';
}
