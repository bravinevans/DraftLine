import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:path_provider/path_provider.dart';

class MonetizationService extends ChangeNotifier {
  static const String proProductId = 'draftline_pro_lifetime';
  // Google official Android Rewarded Ad test unit ID
  static const String _testRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';

  bool _isPro = false;
  bool get isPro => _isPro;

  bool _adsInitialized = false;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  Future<void> init() async {
    await _loadProFlag();
    try {
      if (!kIsWeb && Platform.isAndroid) {
        await MobileAds.instance.initialize();
        _adsInitialized = true;
      }
    } catch (_) {
      _adsInitialized = false;
    }

    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (available) {
        _purchaseSub = InAppPurchase.instance.purchaseStream.listen(
          _onPurchaseUpdated,
          onError: (_) {},
        );
      }
    } catch (_) {
      // Offline or test environment
    }
  }

  Future<File> _flagFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/.draftline_pro_unlocked');
  }

  Future<void> _loadProFlag() async {
    try {
      final file = await _flagFile();
      if (await file.exists()) {
        _isPro = true;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> unlockPro() async {
    _isPro = true;
    notifyListeners();
    try {
      final file = await _flagFile();
      await file.writeAsString('unlocked');
    } catch (_) {}
  }

  Future<bool> purchaseLifetimePro() async {
    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (!available) {
        return false;
      }
      final response = await InAppPurchase.instance.queryProductDetails({
        proProductId,
      });
      if (response.productDetails.isEmpty) {
        return false;
      }
      final param = PurchaseParam(productDetails: response.productDetails.first);
      return await InAppPurchase.instance.buyNonConsumable(purchaseParam: param);
    } catch (_) {
      return false;
    }
  }

  void _onPurchaseUpdated(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      if (purchase.productID == proProductId &&
          (purchase.status == PurchaseStatus.purchased ||
              purchase.status == PurchaseStatus.restored)) {
        unlockPro();
      }
      if (purchase.pendingCompletePurchase) {
        InAppPurchase.instance.completePurchase(purchase);
      }
    }
  }

  /// Shows a rewarded ad before free PDF export; resolves true immediately if Pro
  /// or if offline/ad network is unreachable so writers are never locked out of their scripts.
  Future<bool> authorizePdfExport() async {
    if (_isPro) return true;
    if (!_adsInitialized) return true;

    final completer = Completer<bool>();
    RewardedAd.load(
      adUnitId: _testRewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          var earned = false;
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (ad) {
              ad.dispose();
              if (!completer.isCompleted) {
                completer.complete(earned);
              }
            },
            onAdFailedToShowFullScreenContent: (ad, error) {
              ad.dispose();
              if (!completer.isCompleted) {
                completer.complete(true);
              }
            },
          );
          ad.show(
            onUserEarnedReward: (_, __) {
              earned = true;
            },
          );
        },
        onAdFailedToLoad: (_) {
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        },
      ),
    );

    return completer.future.timeout(
      const Duration(seconds: 12),
      onTimeout: () => true,
    );
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    super.dispose();
  }
}
