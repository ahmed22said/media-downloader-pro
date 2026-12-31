import 'package:dio/dio.dart';

/// Optional AI caption help, only when the user configures their own
/// API key at build time:
/// `flutter run --dart-define=AI_API_KEY=...`
/// (optionally AI_API_BASE_URL / AI_MODEL for an OpenAI-compatible API).
/// Without a key the UI shows an honest disabled state — no fake AI.
class AiCaptionService {
  AiCaptionService([Dio? dio]) : _dio = dio ?? Dio();

  final Dio _dio;

  static const _apiKey = String.fromEnvironment('AI_API_KEY');
  static const _baseUrl = String.fromEnvironment(
    'AI_API_BASE_URL',
    defaultValue: 'https://api.openai.com/v1',
  );
  static const _model = String.fromEnvironment(
    'AI_MODEL',
    defaultValue: 'gpt-4o-mini',
  );

  static bool get isConfigured => _apiKey.isNotEmpty;

  /// Returns a suggested caption, or throws with a readable message.
  Future<String> suggestCaption({
    required String topic,
    required bool arabic,
  }) async {
    if (!isConfigured) {
      throw StateError('AI_API_KEY is not configured');
    }
    final response = await _dio.post<dynamic>(
      '$_baseUrl/chat/completions',
      options: Options(
        headers: {'Authorization': 'Bearer $_apiKey'},
        receiveTimeout: const Duration(seconds: 30),
      ),
      data: {
        'model': _model,
        'messages': [
          {
            'role': 'system',
            'content': arabic
                ? 'اكتب تعليقًا قصيرًا وجذابًا لمنشور على وسائل التواصل، مع هاشتاجات مناسبة. أعد التعليق فقط.'
                : 'Write a short, engaging social media caption with suitable hashtags. Return only the caption.',
          },
          {'role': 'user', 'content': topic},
        ],
      },
    );
    final data = response.data;
    if (data is Map) {
      final choices = data['choices'];
      if (choices is List && choices.isNotEmpty) {
        final message = (choices.first as Map)['message'];
        if (message is Map && message['content'] is String) {
          return (message['content'] as String).trim();
        }
      }
    }
    throw StateError('Unexpected AI response');
  }
}
