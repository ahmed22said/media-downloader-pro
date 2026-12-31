import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'package:media_downloader_pro/l10n/app_localizations.dart';
import 'package:media_downloader_pro/presentation/providers.dart';
import 'package:media_downloader_pro/presentation/theme/app_theme.dart';

/// TODO(configure): create these subscription products in Play Console
/// (Monetize → Products → Subscriptions) with exactly these IDs, then
/// publish the app to at least the internal testing track to test billing.
const kPremiumMonthlyId = 'premium_monthly';
const kPremiumAnnualId = 'premium_annual';
const kPremiumProductIds = {kPremiumMonthlyId, kPremiumAnnualId};

/// TODO(configure): backend base URL for server-side purchase verification.
/// Override at build time: --dart-define=BACKEND_BASE_URL=https://api.yourdomain.com
/// The backend must verify the purchase token with the Google Play Developer
/// API and return {"verified": true} before Premium is granted. The client
/// flag alone is NEVER trusted.
const kBackendBaseUrl = String.fromEnvironment(
  'BACKEND_BASE_URL',
  defaultValue: 'https://api.example.com',
);

class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  bool _loading = true;
  bool _storeAvailable = false;
  bool _purchaseInProgress = false;
  bool _pendingVerification = false;
  String? _error;
  Map<String, ProductDetails> _products = const {};

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _subscription = _iap.purchaseStream.listen(
        _onPurchases,
        onError: (Object e) {
          if (mounted) setState(() => _error = '$e');
        },
      );
      final available = await _iap.isAvailable();
      if (!mounted) return;
      if (!available) {
        setState(() {
          _loading = false;
          _storeAvailable = false;
        });
        return;
      }
      final response = await _iap.queryProductDetails(kPremiumProductIds);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _storeAvailable = true;
        _products = {for (final p in response.productDetails) p.id: p};
        if (response.error != null) _error = response.error!.message;
      });
    } catch (e) {
      // e.g. no Play Store on this device / not configured yet.
      if (mounted) {
        setState(() {
          _loading = false;
          _storeAvailable = false;
          _error = '$e';
        });
      }
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          if (mounted) setState(() => _purchaseInProgress = true);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyWithServer(purchase);
        case PurchaseStatus.error:
          if (mounted) {
            setState(() {
              _purchaseInProgress = false;
              _error = purchase.error?.message;
            });
          }
        case PurchaseStatus.canceled:
          if (mounted) setState(() => _purchaseInProgress = false);
      }
      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  /// Server verification stub: sends the Play purchase token to the backend,
  /// which must validate it with Google before we grant Premium.
  Future<void> _verifyWithServer(PurchaseDetails purchase) async {
    if (mounted) {
      setState(() {
        _purchaseInProgress = false;
        _pendingVerification = true;
      });
    }
    try {
      final response = await Dio(
        BaseOptions(
          baseUrl: kBackendBaseUrl,
          connectTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
        ),
      ).post<Map<String, dynamic>>(
        '/verify-purchase',
        data: {
          'productId': purchase.productID,
          'purchaseToken': purchase.verificationData.serverVerificationData,
          'source': purchase.verificationData.source,
        },
      );
      final verified = response.data?['verified'] == true;
      if (verified) {
        await ref.read(settingsProvider.notifier).setPremiumVerified(true);
        if (mounted) setState(() => _pendingVerification = false);
      }
      // If not verified (or backend not deployed yet), stay in the honest
      // "pending verification" state instead of granting Premium locally.
    } catch (_) {
      // Backend unreachable / not configured yet: keep pending state visible.
    }
  }

  Future<void> _buy(ProductDetails product) async {
    setState(() {
      _purchaseInProgress = true;
      _error = null;
    });
    try {
      await _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _purchaseInProgress = false;
          _error = '$e';
        });
      }
    }
  }

  Future<void> _restore() async {
    setState(() => _error = null);
    try {
      await _iap.restorePurchases();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ar = l10n.isArabic;
    final premiumActive = ref.watch(settingsProvider).premiumVerified;

    final features = <(String, bool, bool)>[
      // (label, free, premium)
      (ar ? 'تنزيل من المنصات المدعومة' : 'Downloads from supported platforms', true, true),
      (ar ? 'اختيار الجودة والصوت فقط' : 'Quality picker & audio-only', true, true),
      (ar ? 'بدون إعلانات' : 'No ads', false, true),
      (ar ? 'تنزيلات متوازية أكثر' : 'More parallel downloads', false, true),
      (ar ? 'تنزيل جماعي من قائمة روابط' : 'Batch download from a link list', false, true),
      (ar ? 'دعم أولوية' : 'Priority support', false, true),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.premium)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: AppColors.gradient,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.workspace_premium_rounded,
                    color: Colors.white, size: 44),
                const SizedBox(height: 12),
                Text(l10n.premiumTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    )),
                const SizedBox(height: 6),
                Text(l10n.premiumSubtitle,
                    style: const TextStyle(color: Colors.white70, height: 1.45)),
              ],
            ),
          ),
          if (premiumActive) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.verified_rounded, color: Colors.green),
                title: Text(l10n.premiumActive),
              ),
            ),
          ],
          if (_pendingVerification) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                title: Text(l10n.pendingVerification),
              ),
            ),
          ],
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Expanded(flex: 3, child: SizedBox()),
                      Expanded(
                        child: Text(l10n.free,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      Expanded(
                        child: Text(l10n.premium,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.electricBlue,
                            )),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  for (final (label, free, premium) in features)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Expanded(flex: 3, child: Text(label)),
                          Expanded(child: _Mark(included: free)),
                          Expanded(child: _Mark(included: premium)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(l10n.choosePlan, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          if (_loading)
            Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 12),
                Text(l10n.loadingPlans),
              ],
            )
          else if (!_storeAvailable || _products.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.storeUnavailable,
                    style: const TextStyle(height: 1.5)),
              ),
            )
          else ...[
            _PlanCard(
              title: l10n.monthly,
              product: _products[kPremiumMonthlyId],
              periodLabel: ar ? '/ شهر' : '/ month',
              enabled: !_purchaseInProgress && !premiumActive,
              onBuy: _buy,
            ),
            const SizedBox(height: 12),
            _PlanCard(
              title: l10n.annual,
              product: _products[kPremiumAnnualId],
              periodLabel: ar ? '/ سنة' : '/ year',
              badge: l10n.bestValue,
              enabled: !_purchaseInProgress && !premiumActive,
              onBuy: _buy,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ],
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _restore,
            icon: const Icon(Icons.restore_rounded),
            label: Text(l10n.restorePurchases),
          ),
          const SizedBox(height: 18),
          Text(
            ar
                ? 'الاشتراك يتجدد تلقائيًا عبر Google Play ما لم يتم إلغاؤه قبل نهاية الفترة الحالية. يمكنك الإلغاء في أي وقت من إعدادات اشتراكات Google Play. يتم تأكيد الدفع عند الشراء، ويُفعَّل Premium بعد تحقق خادمنا من الشراء مع Google Play.'
                : 'Subscriptions renew automatically through Google Play unless canceled before the current period ends. You can cancel anytime in Google Play subscription settings. Payment is charged at purchase, and Premium activates after our server verifies the purchase with Google Play.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.55,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.included});
  final bool included;

  @override
  Widget build(BuildContext context) {
    return Icon(
      included ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
      color: included
          ? AppColors.electricBlue
          : Theme.of(context).colorScheme.outline,
      size: 21,
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.title,
    required this.product,
    required this.periodLabel,
    required this.enabled,
    required this.onBuy,
    this.badge,
  });

  final String title;
  final ProductDetails? product;
  final String periodLabel;
  final String? badge;
  final bool enabled;
  final void Function(ProductDetails product) onBuy;

  @override
  Widget build(BuildContext context) {
    final product = this.product;
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        title: Row(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (badge != null) ...[
              const SizedBox(width: 10),
              Chip(
                label: Text(badge!, style: const TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
        subtitle: Text(
          product == null ? '—' : '${product.price} $periodLabel',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        trailing: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed:
              (enabled && product != null) ? () => onBuy(product) : null,
          child: Text(context.l10n.upgrade),
        ),
      ),
    );
  }
}
