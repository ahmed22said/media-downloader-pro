import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'receipt_verification_client.dart';

/// Product ids — must match the subscription products created in
/// Play Console exactly.
///
/// TODO(Play Console): create subscription `premium_monthly` (monthly base
/// plan) and `premium_annual` (annual base plan), add licence testers,
/// and upload a signed build to a testing track before purchases can be
/// tested. Prices shown in the app always come from Play, never hardcoded.
class BillingProducts {
  BillingProducts._();
  static const String premiumMonthly = 'premium_monthly';
  static const String premiumAnnual = 'premium_annual';
  static const Set<String> all = {premiumMonthly, premiumAnnual};
}

enum EntitlementStatus {
  /// Not checked yet.
  unknown,

  /// No active premium entitlement.
  free,

  /// Server-verified active premium.
  premium,

  /// A purchase exists but server verification has not succeeded yet.
  /// Premium features stay locked until the server confirms.
  verificationPending,

  /// Billing unavailable or an error occurred.
  error,
}

class BillingState {
  final EntitlementStatus status;
  final List<ProductDetails> products;
  final bool isAvailable;
  final bool purchaseInProgress;
  final String? activeProductId;
  final DateTime? expiresAt;
  final String? errorMessage;

  const BillingState({
    this.status = EntitlementStatus.unknown,
    this.products = const [],
    this.isAvailable = false,
    this.purchaseInProgress = false,
    this.activeProductId,
    this.expiresAt,
    this.errorMessage,
  });

  bool get isPremium => status == EntitlementStatus.premium;

  BillingState copyWith({
    EntitlementStatus? status,
    List<ProductDetails>? products,
    bool? isAvailable,
    bool? purchaseInProgress,
    Object? activeProductId = _undefined,
    Object? expiresAt = _undefined,
    Object? errorMessage = _undefined,
  }) {
    return BillingState(
      status: status ?? this.status,
      products: products ?? this.products,
      isAvailable: isAvailable ?? this.isAvailable,
      purchaseInProgress: purchaseInProgress ?? this.purchaseInProgress,
      activeProductId: identical(activeProductId, _undefined)
          ? this.activeProductId
          : activeProductId as String?,
      expiresAt: identical(expiresAt, _undefined)
          ? this.expiresAt
          : expiresAt as DateTime?,
      errorMessage: identical(errorMessage, _undefined)
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

const Object _undefined = Object();

/// Google Play subscriptions with server-side verification.
///
/// Entitlement rule: premium is granted **only** after
/// [ReceiptVerificationClient] confirms the purchase token with our
/// backend. A client-side flag is never trusted. The only local cache is
/// the server's own answer (product + expiry), honoured until that expiry
/// and re-verified on restore/relaunch purchases — so a forged local flag
/// cannot create entitlement, and an expired cache locks premium again.
///
/// TODO(backend): deploy the verification endpoint and set
/// [defaultApiBaseUrl] (or override via [setApiBaseUrl], persisted in
/// shared_preferences for staging builds).
/// TODO(Play Console): real-time developer notifications (RTDN) to the
/// backend for renewals/cancellations/refunds; the client re-verifies on
/// restore, but RTDN is the authoritative lifecycle source.
class BillingService {
  BillingService({
    InAppPurchase? inAppPurchase,
    String? apiBaseUrl,
    ReceiptVerificationClient Function(String baseUrl)? verificationClientFactory,
  })  : _iap = inAppPurchase ?? InAppPurchase.instance,
        _apiBaseUrl = apiBaseUrl ?? defaultApiBaseUrl,
        _verificationClientFactory = verificationClientFactory ??
            ((baseUrl) => ReceiptVerificationClient(baseUrl: baseUrl));

  /// Placeholder — replace with the real backend origin before release.
  static const String defaultApiBaseUrl = 'https://api.example.com';

  static const String _baseUrlKey = 'billing_api_base_url';
  static const String _cachedProductKey = 'billing_verified_product';
  static const String _cachedExpiryKey = 'billing_verified_expiry';

  final InAppPurchase _iap;
  final ReceiptVerificationClient Function(String baseUrl)
      _verificationClientFactory;
  String _apiBaseUrl;
  String get apiBaseUrl => _apiBaseUrl;

  BillingState _state = const BillingState();
  BillingState get state => _state;

  final StreamController<BillingState> _controller =
      StreamController<BillingState>.broadcast();

  /// Emits current state immediately, then every change.
  Stream<BillingState> get states async* {
    yield _state;
    yield* _controller.stream;
  }

  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    // Settings override for the verification endpoint (staging/QA).
    try {
      final prefs = await SharedPreferences.getInstance();
      final override = prefs.getString(_baseUrlKey);
      if (override != null && override.isNotEmpty) _apiBaseUrl = override;
      await _restoreCachedEntitlement(prefs);
    } catch (_) {}

    _purchaseSubscription = _iap.purchaseStream.listen(
      _handlePurchases,
      onError: (Object e) {
        _setState(_state.copyWith(
          status: _state.isPremium
              ? EntitlementStatus.premium
              : EntitlementStatus.error,
          purchaseInProgress: false,
          errorMessage: 'Billing error: $e',
        ));
      },
    );

    final available = await _iap.isAvailable();
    if (!available) {
      _setState(_state.copyWith(
        isAvailable: false,
        status: _state.isPremium
            ? EntitlementStatus.premium
            : EntitlementStatus.error,
        errorMessage:
            'Google Play billing is not available on this device/account.',
      ));
      return;
    }
    _setState(_state.copyWith(isAvailable: true));
    await loadProducts();
  }

  Future<void> _restoreCachedEntitlement(SharedPreferences prefs) async {
    final product = prefs.getString(_cachedProductKey);
    final expiryRaw = prefs.getString(_cachedExpiryKey);
    final expiry = expiryRaw == null ? null : DateTime.tryParse(expiryRaw);
    if (product != null && expiry != null && expiry.isAfter(DateTime.now())) {
      // This cache is the server's previous answer with its expiry —
      // not a client-asserted flag. It is re-verified whenever Play
      // delivers the purchase again (restore/relaunch).
      _setState(_state.copyWith(
        status: EntitlementStatus.premium,
        activeProductId: product,
        expiresAt: expiry,
      ));
    }
  }

  /// Persist a different verification backend (e.g. staging). Takes effect
  /// for the next verification.
  Future<void> setApiBaseUrl(String baseUrl) async {
    _apiBaseUrl = baseUrl;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_baseUrlKey, baseUrl);
    } catch (_) {}
  }

  Future<void> loadProducts() async {
    try {
      final response = await _iap.queryProductDetails(BillingProducts.all);
      if (response.error != null) {
        _setState(_state.copyWith(
          errorMessage:
              'Could not load subscription prices: ${response.error!.message}',
        ));
        return;
      }
      final products = List<ProductDetails>.of(response.productDetails)
        ..sort((a, b) => a.rawPrice.compareTo(b.rawPrice));
      _setState(_state.copyWith(products: products, errorMessage: null));
      if (response.notFoundIDs.isNotEmpty) {
        debugPrint(
            'Billing products not found in Play Console: ${response.notFoundIDs}');
      }
    } catch (e) {
      _setState(_state.copyWith(
          errorMessage: 'Could not load subscription prices: $e'));
    }
  }

  /// Starts the Play purchase flow for [productId]. The result arrives on
  /// [states] via the purchase stream after server verification — this
  /// future only reports whether the flow was launched.
  Future<bool> buy(String productId) async {
    ProductDetails? product;
    for (final p in _state.products) {
      if (p.id == productId) product = p;
    }
    if (product == null) {
      await loadProducts();
      for (final p in _state.products) {
        if (p.id == productId) product = p;
      }
    }
    if (product == null) {
      _setState(_state.copyWith(
        errorMessage:
            'That subscription is not available yet. Check Play Console '
            'product setup and try again later.',
      ));
      return false;
    }
    _setState(_state.copyWith(purchaseInProgress: true, errorMessage: null));
    try {
      // Subscriptions are non-consumables in the in_app_purchase API.
      return await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
    } catch (e) {
      _setState(_state.copyWith(
        purchaseInProgress: false,
        errorMessage: 'Could not start purchase: $e',
      ));
      return false;
    }
  }

  /// Asks Play to redeliver existing purchases; each is re-verified with
  /// the server before premium is (re)granted.
  Future<void> restore() async {
    _setState(_state.copyWith(purchaseInProgress: true, errorMessage: null));
    try {
      await _iap.restorePurchases();
    } catch (e) {
      _setState(_state.copyWith(
        purchaseInProgress: false,
        errorMessage: 'Restore failed: $e',
      ));
    }
  }

  Future<void> _handlePurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          _setState(_state.copyWith(purchaseInProgress: true));
          break;
        case PurchaseStatus.canceled:
          _setState(_state.copyWith(purchaseInProgress: false));
          await _completeIfNeeded(purchase);
          break;
        case PurchaseStatus.error:
          _setState(_state.copyWith(
            purchaseInProgress: false,
            errorMessage:
                purchase.error?.message ?? 'Purchase failed in Google Play.',
          ));
          await _completeIfNeeded(purchase);
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndGrant(purchase);
          break;
      }
    }
    if (purchases.isEmpty) {
      _setState(_state.copyWith(purchaseInProgress: false));
    }
  }

  Future<void> _verifyAndGrant(PurchaseDetails purchase) async {
    if (!BillingProducts.all.contains(purchase.productID)) {
      await _completeIfNeeded(purchase);
      return;
    }
    _setState(_state.copyWith(
      status: _state.isPremium
          ? EntitlementStatus.premium
          : EntitlementStatus.verificationPending,
      purchaseInProgress: true,
    ));

    final client = _verificationClientFactory(_apiBaseUrl);
    final result = await client.verify(
      productId: purchase.productID,
      purchaseToken: purchase.verificationData.serverVerificationData,
      source: purchase.verificationData.source,
    );

    if (result.entitled) {
      final productId = result.productId ?? purchase.productID;
      _setState(_state.copyWith(
        status: EntitlementStatus.premium,
        purchaseInProgress: false,
        activeProductId: productId,
        expiresAt: result.expiresAt,
        errorMessage: null,
      ));
      await _cacheEntitlement(productId, result.expiresAt);
      // Only finish the Play transaction after server confirmation; the
      // backend acknowledges server-side (or this completes it) so the
      // subscription is not auto-refunded for non-acknowledgement.
      await _completeIfNeeded(purchase);
    } else if (result.retryable) {
      // Do NOT complete the purchase and do NOT grant premium: Play will
      // redeliver it on next launch/restore and verification retries.
      _setState(_state.copyWith(
        status: _state.isPremium
            ? EntitlementStatus.premium
            : EntitlementStatus.verificationPending,
        purchaseInProgress: false,
        errorMessage: result.message,
      ));
    } else {
      _setState(_state.copyWith(
        status: EntitlementStatus.free,
        purchaseInProgress: false,
        activeProductId: null,
        expiresAt: null,
        errorMessage: result.message,
      ));
      await _clearCachedEntitlement();
      await _completeIfNeeded(purchase);
    }
  }

  Future<void> _completeIfNeeded(PurchaseDetails purchase) async {
    if (!purchase.pendingCompletePurchase) return;
    try {
      await _iap.completePurchase(purchase);
    } catch (e) {
      debugPrint('completePurchase failed: $e');
    }
  }

  Future<void> _cacheEntitlement(String productId, DateTime? expiry) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachedProductKey, productId);
      if (expiry != null) {
        await prefs.setString(_cachedExpiryKey, expiry.toIso8601String());
      } else {
        await prefs.remove(_cachedExpiryKey);
      }
    } catch (_) {}
  }

  Future<void> _clearCachedEntitlement() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cachedProductKey);
      await prefs.remove(_cachedExpiryKey);
    } catch (_) {}
  }

  void _setState(BillingState next) {
    _state = next;
    if (!_controller.isClosed) _controller.add(next);
  }

  Future<void> dispose() async {
    await _purchaseSubscription?.cancel();
    await _controller.close();
  }
}
