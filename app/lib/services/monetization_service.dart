import 'dart:convert';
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
  static const String _configuredRewardedAdUnitId = String.fromEnvironment(
    'ADMOB_REWARDED_UNIT_ID',
    defaultValue: _testRewardedAdUnitId,
  );
  static String get _effectiveRewardedAdUnitId =>
      _configuredRewardedAdUnitId.trim().isNotEmpty
          ? _configuredRewardedAdUnitId.trim()
          : _testRewardedAdUnitId;

  bool _isLifetimePro = false;
  bool _hasUsedPreview = false;
  DateTime? _previewUntil;

  bool get isLifetimePro => _isLifetimePro;
  bool get hasUsedPreview => _hasUsedPreview;

  bool get isPreviewActive {
    if (_isLifetimePro || _previewUntil == null) return false;
    return DateTime.now().isBefore(_previewUntil!);
  }

  bool get canStartPreview =>
      !_isLifetimePro && !isPreviewActive && !_hasUsedPreview;

  bool get _isPro => _isLifetimePro || isPreviewActive;

  String get previewRemainingLabel {
    if (!isPreviewActive) return '';
    final diff = _previewUntil!.difference(DateTime.now());
    final mins = diff.inMinutes.clamp(1, 5);
    return '$mins min left';
  }

  Future<File?> _proStateFile() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File('${dir.path}/draftline_pro_state.json');
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveProState() async {
    final file = await _proStateFile();
    if (file == null) return;
    try {
      await file.writeAsString(jsonEncode({
        'isLifetimePro': _isLifetimePro,
        'hasUsedPreview': _hasUsedPreview,
        'previewUntilMs': _previewUntil?.millisecondsSinceEpoch,
      }));
    } catch (_) {}
  }

  Future<void> _loadProState() async {
    final file = await _proStateFile();
    if (file == null) return;
    try {
      if (await file.exists()) {
        final map = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _isLifetimePro = (map['isLifetimePro'] as bool?) ?? false;
        _hasUsedPreview = (map['hasUsedPreview'] as bool?) ?? false;
        final untilMs = map['previewUntilMs'] as int?;
        if (untilMs != null) {
          final dt = DateTime.fromMillisecondsSinceEpoch(untilMs);
          if (DateTime.now().isBefore(dt)) {
            _previewUntil = dt;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> startPreview({Duration duration = const Duration(minutes: 5)}) async {
    if (!canStartPreview) return;
    _hasUsedPreview = true;
    _previewUntil = DateTime.now().add(duration);
    await _saveProState();
    notifyListeners();
  }

  Future<void> endPreview() async {
    _previewUntil = null;
    await _saveProState();
    notifyListeners();
  }
  bool get isPro => _isPro;

  bool _adsInitialized = false;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  Future<void> init() async {
    await _loadProState();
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
        _isLifetimePro = true;
    _previewUntil = null;
    _saveProState();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> unlockPro() async {
    _isLifetimePro = true;
    _previewUntil = null;
    await _saveProState();
    notifyListeners();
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

  Future<bool> restorePurchases() async {
    try {
      final available = await InAppPurchase.instance.isAvailable();
      if (!available) return false;
      await InAppPurchase.instance.restorePurchases();
      return true;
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
    var adLoaded = false;
    final loadTimeout = Timer(const Duration(seconds: 10), () {
      if (!adLoaded && !completer.isCompleted) {
        completer.complete(true);
      }
    });

    RewardedAd.load(
      adUnitId: _effectiveRewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          adLoaded = true;
          loadTimeout.cancel();
          if (completer.isCompleted) {
            ad.dispose();
            return;
          }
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
          loadTimeout.cancel();
          if (!completer.isCompleted) {
            completer.complete(true);
          }
        },
      ),
    );

    return completer.future;
  }

  @override
  void dispose() {
    _purchaseSub?.cancel();
    super.dispose();
  }
}
