import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/data/providers/direct_url_provider.dart';
import '../../lib/domain/entities/platform_type.dart';
import '../../lib/domain/repositories/media_repository.dart';
import 'helpers/mock_http_adapter.dart';

void main() {
  group('DirectUrlProvider', () {
    test('HEAD probe success builds one real format', () async {
      final adapter = MockHttpAdapter((options) {
        expect(options.method, 'HEAD');
        return emptyResponse(headers: {
          Headers.contentTypeHeader: ['video/mp4'],
          Headers.contentLengthHeader: ['12900000'],
        });
      });
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result = await provider
          .analyze(Uri.parse('https://example.com/videos/my-holiday.mp4'));

      expect(result, isA<AnalysisSuccess>());
      final media = (result as AnalysisSuccess).media;
      expect(media.platform, PlatformType.directUrl);
      expect(media.title, 'my holiday');
      expect(media.formats, hasLength(1));
      final format = media.formats.single;
      expect(format.container, 'mp4');
      expect(format.sizeBytes, 12900000);
      expect(format.isAudioOnly, isFalse);
      expect(format.label, contains('MP4'));
      expect(format.label, contains('MB'));
      expect(format.downloadUrl,
          'https://example.com/videos/my-holiday.mp4');
    });

    test('non-media content type is rejected honestly', () async {
      final adapter = MockHttpAdapter((_) => emptyResponse(headers: {
            Headers.contentTypeHeader: ['text/html; charset=utf-8'],
            Headers.contentLengthHeader: ['5123'],
          }));
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result =
          await provider.analyze(Uri.parse('https://example.com/page.mp4'));

      expect(result, isA<AnalysisError>());
      expect((result as AnalysisError).message, contains('text/html'));
    });

    test('404 is an error, not a fake success', () async {
      final adapter =
          MockHttpAdapter((_) => emptyResponse(statusCode: 404));
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result =
          await provider.analyze(Uri.parse('https://example.com/gone.mp4'));

      expect(result, isA<AnalysisError>());
      expect((result as AnalysisError).message, contains('404'));
    });

    test('403 explains sign-in cannot be bypassed', () async {
      final adapter = MockHttpAdapter((options) {
        // HEAD and the Range fallback both refuse.
        return emptyResponse(statusCode: 403);
      });
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result = await provider
          .analyze(Uri.parse('https://example.com/private.mp4'));

      expect(result, isA<AnalysisError>());
      expect((result as AnalysisError).message, contains('cannot bypass'));
    });

    test('falls back to Range GET when HEAD is refused (405)', () async {
      final adapter = MockHttpAdapter((options) {
        if (options.method == 'HEAD') {
          return emptyResponse(statusCode: 405);
        }
        expect(options.method, 'GET');
        expect(
          options.headers.entries
              .firstWhere((e) => e.key.toLowerCase() == 'range')
              .value,
          'bytes=0-0');
        return bytesResponse([0], statusCode: 206, headers: {
          Headers.contentTypeHeader: ['video/webm'],
          'content-range': ['bytes 0-0/5242880'],
        });
      });
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result =
          await provider.analyze(Uri.parse('https://example.com/clip.webm'));

      expect(result, isA<AnalysisSuccess>());
      final format = (result as AnalysisSuccess).media.formats.single;
      expect(format.container, 'webm');
      expect(format.sizeBytes, 5242880); // from Content-Range total
    });

    test('octet-stream with audio extension is accepted as audio', () async {
      final adapter = MockHttpAdapter((_) => emptyResponse(headers: {
            Headers.contentTypeHeader: ['application/octet-stream'],
            Headers.contentLengthHeader: ['3145728'],
          }));
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result =
          await provider.analyze(Uri.parse('https://example.com/song.mp3'));

      expect(result, isA<AnalysisSuccess>());
      final format = (result as AnalysisSuccess).media.formats.single;
      expect(format.container, 'mp3');
      expect(format.isAudioOnly, isTrue);
      expect(format.label, contains('Audio'));
    });

    test('network failure is an honest error', () async {
      final adapter = MockHttpAdapter((options) {
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
        );
      });
      final provider = DirectUrlProvider(dio: dioWithAdapter(adapter));

      final result =
          await provider.analyze(Uri.parse('https://example.com/a.mp4'));

      expect(result, isA<AnalysisError>());
    });
  });
}
