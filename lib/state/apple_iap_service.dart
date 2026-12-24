import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

import 'entitlement.dart';

/// Product IDs configured as Non-Renewing Subscriptions in App Store Connect.
class AppleIapProducts {
  const AppleIapProducts._();

  static const String sprint30 = 'com.baigorpor.app.sprint30';
  static const String season180 = 'com.baigorpor.app.season180';
  static const String annual365 = 'com.baigorpor.app.annual365';

  static const Set<String> allIds = {sprint30, season180, annual365};

  static String productIdFor(ExamPassTier tier) => switch (tier) {
        ExamPassTier.sprint30 => sprint30,
        ExamPassTier.season180 => season180,
        ExamPassTier.annual365 => annual365,
        _ => annual365,
      };
}

class AppleIapResult {
  const AppleIapResult({
    required this.ok,
    this.canceled = false,
    this.message,
  });

  final bool ok;
  final bool canceled;
  final String? message;
}

/// Callback invoked to verify a StoreKit receipt (JWS or legacy PKCS7 Base64) on the server.
typedef AppleReceiptVerifier = Future<void> Function({
  required String productId,
  required String serverVerificationData,
  String? purchaseId,
  required bool isRestore,
});

/// Client-side Apple StoreKit wrapper supporting both StoreKit 2 JWS
/// and StoreKit 1 legacy Base64 receipts via `verifyAppleReceipt`.
class AppleIapService {
  AppleIapService({InAppPurchase? iap}) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final Map<String, ProductDetails> _products = {};

  bool _isAvailable = false;
  bool get isAvailable => _isAvailable;

  String? localizedPriceFor(ExamPassTier tier) {
    final pid = AppleIapProducts.productIdFor(tier);
    return _products[pid]?.price;
  }

  Future<bool> loadProducts() async {
    _isAvailable = await _iap.isAvailable();
    if (!_isAvailable) return false;
    final response = await _iap.queryProductDetails(AppleIapProducts.allIds);
    _products.clear();
    for (final p in response.productDetails) {
      _products[p.id] = p;
    }
    return _products.isNotEmpty;
  }

  /// Starts a purchase or restore and resolves once StoreKit + server verification finish.
  Future<AppleIapResult> purchase({
    required ExamPassTier tier,
    required AppleReceiptVerifier verifyOnServer,
  }) async {
    if (!_isAvailable) {
      final loaded = await loadProducts();
      if (!loaded) {
        return const AppleIapResult(
          ok: false,
          message: 'ไม่สามารถเชื่อมต่อ App Store ได้ในขณะนี้ กรุณาลองใหม่อีกครั้ง',
        );
      }
    }
    final productId = AppleIapProducts.productIdFor(tier);
    final details = _products[productId];
    if (details == null) {
      return const AppleIapResult(
        ok: false,
        message: 'ยังไม่พบรายการแพ็กเกจนี้ใน App Store กรุณาลองใหม่ภายหลัง',
      );
    }

    return _runTransactionFlow(
      verifyOnServer: verifyOnServer,
      isRestore: false,
      trigger: () => _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: details),
      ),
    );
  }

  Future<AppleIapResult> restore({
    required AppleReceiptVerifier verifyOnServer,
  }) async {
    if (!_isAvailable) {
      await loadProducts();
      if (!_isAvailable) {
        return const AppleIapResult(
          ok: false,
          message: 'ไม่สามารถเชื่อมต่อ App Store เพื่อกู้คืนการซื้อได้',
        );
      }
    }
    return _runTransactionFlow(
      verifyOnServer: verifyOnServer,
      isRestore: true,
      trigger: () => _iap.restorePurchases(),
    );
  }

  Future<AppleIapResult> _runTransactionFlow({
    required AppleReceiptVerifier verifyOnServer,
    required bool isRestore,
    required Future<dynamic> Function() trigger,
  }) async {
    final completer = Completer<AppleIapResult>();
    var verifiedCount = 0;

    await _subscription?.cancel();
    _subscription = _iap.purchaseStream.listen(
      (purchases) async {
        for (final purchase in purchases) {
          if (purchase.status == PurchaseStatus.pending) continue;

          if (purchase.status == PurchaseStatus.canceled) {
            if (!completer.isCompleted) {
              completer.complete(const AppleIapResult(
                ok: false,
                canceled: true,
                message: 'ยกเลิกการทำรายการแล้ว',
              ));
            }
            continue;
          }

          if (purchase.status == PurchaseStatus.error) {
            if (!completer.isCompleted) {
              completer.complete(AppleIapResult(
                ok: false,
                message: purchase.error?.message ?? 'การชำระเงินไม่สำเร็จ กรุณาลองใหม่',
              ));
            }
            if (purchase.pendingCompletePurchase) {
              await _iap.completePurchase(purchase);
            }
            continue;
          }

          if (purchase.status == PurchaseStatus.purchased ||
              purchase.status == PurchaseStatus.restored) {
            final receiptData = purchase.verificationData.serverVerificationData;
            try {
              await verifyOnServer(
                productId: purchase.productID,
                serverVerificationData: receiptData,
                purchaseId: purchase.purchaseID,
                isRestore: isRestore || purchase.status == PurchaseStatus.restored,
              );
              verifiedCount++;
              if (purchase.pendingCompletePurchase) {
                await _iap.completePurchase(purchase);
              }
              if (!isRestore && !completer.isCompleted) {
                completer.complete(const AppleIapResult(ok: true));
              }
            } catch (e) {
              if (!completer.isCompleted) {
                completer.complete(AppleIapResult(
                  ok: false,
                  message: e.toString(),
                ));
              }
            }
          }
        }
      },
      onError: (Object err) {
        if (!completer.isCompleted) {
          completer.complete(AppleIapResult(ok: false, message: err.toString()));
        }
      },
    );

    try {
      await trigger();
    } catch (e) {
      if (!completer.isCompleted) {
        completer.complete(AppleIapResult(ok: false, message: e.toString()));
      }
    }

    final timeoutDuration = isRestore ? const Duration(seconds: 10) : const Duration(seconds: 120);
    return completer.future
        .timeout(
          timeoutDuration,
          onTimeout: () => isRestore
              ? AppleIapResult(
                  ok: verifiedCount > 0,
                  message: verifiedCount > 0
                      ? 'กู้คืนสิทธิ์เรียบร้อยแล้ว'
                      : 'ไม่พบรายการซื้อที่ยังมีผลอยู่ภายใต้ Apple ID นี้',
                )
              : const AppleIapResult(
                  ok: false,
                  message: 'หมดเวลารอยืนยันรายการจาก App Store กรุณากด "กู้คืนการซื้อ" หากถูกตัดเงินแล้ว',
                ),
        )
        .whenComplete(() async {
          await _subscription?.cancel();
          _subscription = null;
        });
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
  }
}
