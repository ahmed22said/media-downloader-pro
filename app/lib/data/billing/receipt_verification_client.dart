import 'package:dio/dio.dart';

/// Result of asking our backend to verify a Google Play purchase.
class VerificationResult {
  /// True only when the server confirmed an active entitlement.
  final bool entitled;
  final String? productId;
  final DateTime? expiresAt;

  /// Human-readable reason when not entitled / verification failed.
  final String? message;

  /// True when verification could not be completed (network/server error)
  /// and should be retried later, as opposed to a definitive "not entitled".
  final bool retryable;

  const VerificationResult({
    required this.entitled,
    this.productId,
    this.expiresAt,
    this.message,
    this.retryable = false,
  });

  const VerificationResult.notEntitled(String message)
      : entitled = false,
        productId = null,
        expiresAt = null,
        message = message,
        retryable = false;

  const VerificationResult.retryableFailure(String message)
      : entitled = false,
        productId = null,
        expiresAt = null,
        message = message,
        retryable = true;
}

/// Client for the backend receipt-verification endpoint.
///
/// The client must NEVER grant premium based on a local flag or on Play's
/// client-side purchase state alone — purchase tokens can be forged on a
/// rooted device. The backend is expected to:
///   1. Call the Google Play Developer API
///      (`purchases.subscriptionsv2.get`) with the purchase token,
///   2. Check product id, expiry, acknowledgement and account state,
///   3. Acknowledge the purchase if needed,
///   4. Respond `200 {"entitled": true, "productId": "...",
///      "expiresAt": "<ISO-8601>"}` or `{"entitled": false, ...}`.
///
/// TODO(backend): implement `POST /v1/billing/verify` as described, with
/// Play Console service-account credentials kept server-side only.
class ReceiptVerificationClient {
  ReceiptVerificationClient({
    required String baseUrl,
    Dio? dio,
  })  : _baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
        _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 20),
            ));

  final String _baseUrl;
  final Dio _dio;

  String get baseUrl => _baseUrl;

  Future<VerificationResult> verify({
    required String productId,
    required String purchaseToken,
    required String source,
  }) async {
    if (purchaseToken.isEmpty) {
      return const VerificationResult.notEntitled(
          'Purchase token was empty; cannot verify entitlement.');
    }
    try {
      final response = await _dio.post<dynamic>(
        '$_baseUrl/v1/billing/verify',
        data: {
          'productId': productId,
          'purchaseToken': purchaseToken,
          'source': source,
          'platform': 'android',
        },
        options: Options(
          contentType: Headers.jsonContentType,
          validateStatus: (_) => true,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status >= 500) {
        return VerificationResult.retryableFailure(
            'Verification server error (HTTP $status). Premium will be '
            'activated once verification succeeds.');
      }
      final data = response.data;
      if (data is! Map) {
        return const VerificationResult.retryableFailure(
            'Unexpected response from the verification server.');
      }
      final entitled = data['entitled'] == true;
      if (!entitled) {
        return VerificationResult.notEntitled(
          (data['message'] as String?) ??
              'The server could not confirm an active subscription.',
        );
      }
      return VerificationResult(
        entitled: true,
        productId: (data['productId'] as String?) ?? productId,
        expiresAt: DateTime.tryParse((data['expiresAt'] as String?) ?? ''),
      );
    } on DioException catch (e) {
      return VerificationResult.retryableFailure(
          'Could not reach the verification server (${e.type.name}). '
          'Your purchase is safe with Google Play; premium activates '
          'after verification.');
    } catch (_) {
      return const VerificationResult.retryableFailure(
          'Verification failed unexpectedly and will be retried.');
    }
  }
}
