import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/data/billing/receipt_verification_client.dart';
import 'helpers/mock_http_adapter.dart';

void main() {
  group('ReceiptVerificationClient', () {
    test('entitled only when server confirms', () async {
      late RequestOptions seen;
      final adapter = MockHttpAdapter((options) {
        seen = options;
        return jsonResponse({
          'entitled': true,
          'productId': 'premium_monthly',
          'expiresAt': '2027-02-01T00:00:00.000Z',
        });
      });
      final client = ReceiptVerificationClient(
        baseUrl: 'https://api.example.com/',
        dio: dioWithAdapter(adapter),
      );

      final result = await client.verify(
        productId: 'premium_monthly',
        purchaseToken: 'token-123',
        source: 'google_play',
      );

      expect(result.entitled, isTrue);
      expect(result.productId, 'premium_monthly');
      expect(result.expiresAt, DateTime.utc(2027, 2, 1));
      expect(seen.uri.toString(),
          'https://api.example.com/v1/billing/verify');
      expect((seen.data as Map)['purchaseToken'], 'token-123');
    });

    test('server saying not entitled is definitive', () async {
      final adapter = MockHttpAdapter(
          (_) => jsonResponse({'entitled': false, 'message': 'Expired'}));
      final client = ReceiptVerificationClient(
        baseUrl: 'https://api.example.com',
        dio: dioWithAdapter(adapter),
      );

      final result = await client.verify(
        productId: 'premium_annual',
        purchaseToken: 'token-123',
        source: 'google_play',
      );

      expect(result.entitled, isFalse);
      expect(result.retryable, isFalse);
      expect(result.message, 'Expired');
    });

    test('server/network failure is retryable and never entitled', () async {
      final adapter = MockHttpAdapter(
          (_) => jsonResponse({'error': 'boom'}, statusCode: 500));
      final client = ReceiptVerificationClient(
        baseUrl: 'https://api.example.com',
        dio: dioWithAdapter(adapter),
      );

      final result = await client.verify(
        productId: 'premium_monthly',
        purchaseToken: 'token-123',
        source: 'google_play',
      );

      expect(result.entitled, isFalse);
      expect(result.retryable, isTrue);
    });

    test('empty token never reaches the server', () async {
      var called = false;
      final adapter = MockHttpAdapter((_) {
        called = true;
        return jsonResponse({'entitled': true});
      });
      final client = ReceiptVerificationClient(
        baseUrl: 'https://api.example.com',
        dio: dioWithAdapter(adapter),
      );

      final result = await client.verify(
        productId: 'premium_monthly',
        purchaseToken: '',
        source: 'google_play',
      );

      expect(result.entitled, isFalse);
      expect(called, isFalse);
    });
  });
}
