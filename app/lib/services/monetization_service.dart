import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:path_provider/path_provider.dart';

class MonetizationService extends ChangeNotifier {
  static const String proProductId = 'draftline_pro_lifetime';
  static const int maxRewardedAdsPerHour = 6;
  static const int _minAdsBeforeNoFillCap = 3;
  static const Duration _adCapWindow = Duration(hours: 1);
  static const Duration postCapCooldown = Duration(minutes: 5);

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
  Timer? _previewTimer;
  final List<DateTime> _adImpressionTimes = [];
  DateTime? _nextFreeExportAllowedAt;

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

  void _pruneOldImpressions() {
    final now = DateTime.now();
    final cutoff = now.subtract(_adCapWindow);
    _adImpressionTimes.removeWhere((t) => t.isBefore(cutoff));
    if (_nextFreeExportAllowedAt != null &&
        !now.isBefore(_nextFreeExportAllowedAt!)) {
      _nextFreeExportAllowedAt = null;
    }
  }

  int get recentAdImpressionsCount {
    _pruneOldImpressions();
    return _adImpressionTimes.length;
  }

  bool get isHourlyAdCapReached =>
      recentAdImpressionsCount >= maxRewardedAdsPerHour;

  bool get isCooldownActive {
    if (_isPro) return false;
    _pruneOldImpressions();
    if (_nextFreeExportAllowedAt == null) return false;
    return DateTime.now().isBefore(_nextFreeExportAllowedAt!);
  }

  Duration get remainingCooldown {
    if (!isCooldownActive) return Duration.zero;
    final diff = _nextFreeExportAllowedAt!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get cooldownRemainingLabel {
    final rem = remainingCooldown;
    if (rem <= Duration.zero) return '0s';
    final mins = rem.inMinutes;
    final secs = rem.inSeconds % 60;
    if (mins > 0) {
      return '${mins}m ${secs.toString().padLeft(2, '0')}s';
    }
    return '${secs}s';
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
      _pruneOldImpressions();
      await file.writeAsString(jsonEncode({
        'isLifetimePro': _isLifetimePro,
        'hasUsedPreview': _hasUsedPreview,
        'previewUntilMs': _previewUntil?.millisecondsSinceEpoch,
        'adImpressionTimesMs':
            _adImpressionTimes.map((t) => t.millisecondsSinceEpoch).toList(),
        'nextFreeExportAllowedAtMs':
            _nextFreeExportAllowedAt?.millisecondsSinceEpoch,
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
            _schedulePreviewExpiry();
          }
        }
        final rawTimes = map['adImpressionTimesMs'];
        if (rawTimes is List) {
          _adImpressionTimes
            ..clear()
            ..addAll(
              rawTimes
                  .whereType<int>()
                  .map((ms) => DateTime.fromMillisecondsSinceEpoch(ms)),
            );
        }
        final nextAllowedMs = map['nextFreeExportAllowedAtMs'] as int?;
        if (nextAllowedMs != null) {
          final dt = DateTime.fromMillisecondsSinceEpoch(nextAllowedMs);
          if (DateTime.now().isBefore(dt)) {
            _nextFreeExportAllowedAt = dt;
          }
        }
        _pruneOldImpressions();
      }
    } catch (_) {}
  }

  void _schedulePreviewExpiry() {
    _previewTimer?.cancel();
    _previewTimer = null;
    final until = _previewUntil;
    if (_isLifetimePro || until == null) return;
    final remaining = until.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _previewUntil = null;
      return;
    }
    _previewTimer = Timer(remaining, () {
      _previewUntil = null;
      _previewTimer = null;
      unawaited(_saveProState());
      notifyListeners();
    });
  }

  Future<void> startPreview({Duration duration = const Duration(minutes: 5)}) async {
    if (!canStartPreview) return;
    _hasUsedPreview = true;
    _previewUntil = DateTime.now().add(duration);
    _schedulePreviewExpiry();
    await _saveProState();
    notifyListeners();
  }

  Future<void> endPreview() async {
    _previewTimer?.cancel();
    _previewTimer = null;
    _previewUntil = null;
    await _saveProState();
    notifyListeners();
  }

  bool get isPro => _isPro;

  bool _adsInitialized = false;
  RewardedAd? _preloadedAd;
  Completer<RewardedAd?>? _preloadCompleter;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;

  Future<RewardedAd?> _preloadRewardedAd() {
    if (_isPro || !_adsInitialized || isHourlyAdCapReached || isCooldownActive) {
      return Future.value(null);
    }
    if (_preloadedAd != null) return Future.value(_preloadedAd);
    if (_preloadCompleter != null) return _preloadCompleter!.future;

    final completer = Completer<RewardedAd?>();
    _preloadCompleter = completer;

    RewardedAd.load(
      adUnitId: _effectiveRewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _preloadCompleter = null;
          if (_isPro || isHourlyAdCapReached || isCooldownActive) {
            ad.dispose();
            if (!completer.isCompleted) completer.complete(null);
            return;
          }
          _preloadedAd = ad;
          debugPrint('[DraftLineAds] Preloaded rewarded ad ready');
          if (!completer.isCompleted) completer.complete(ad);
        },
        onAdFailedToLoad: (error) {
          _preloadCompleter = null;
          debugPrint('[DraftLineAds] Preload failed (${error.code}): ${error.message}');
          if (!completer.isCompleted) completer.complete(null);
        },
      ),
    );

    return completer.future;
  }

  Future<void> init() async {
    await _loadProState();
    await _loadProFlag();
    try {
      if (!kIsWeb && Platform.isAndroid) {
        await MobileAds.instance.initialize();
        _adsInitialized = true;
        unawaited(_preloadRewardedAd());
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
        _nextFreeExportAllowedAt = null;
        await _saveProState();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> unlockPro() async {
    _previewTimer?.cancel();
    _previewTimer = null;
    _isLifetimePro = true;
    _previewUntil = null;
    _nextFreeExportAllowedAt = null;
    _preloadedAd?.dispose();
    _preloadedAd = null;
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

  void _recordAdImpression() {
    _adImpressionTimes.add(DateTime.now());
    _pruneOldImpressions();
    if (_adImpressionTimes.length >= maxRewardedAdsPerHour) {
      _nextFreeExportAllowedAt = DateTime.now().add(postCapCooldown);
    }
    unawaited(_saveProState());
    debugPrint(
      '[DraftLineAds] Impression recorded (${_adImpressionTimes.length}/$maxRewardedAdsPerHour in past hour)',
    );
  }

  Future<bool> _showRewardedAd(RewardedAd ad) {
    final completer = Completer<bool>();
    var earned = false;
    var impressionRecorded = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        if (!impressionRecorded) {
          impressionRecorded = true;
          _recordAdImpression();
        }
      },
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!isHourlyAdCapReached && !isCooldownActive) {
          unawaited(_preloadRewardedAd());
        }
        if (!completer.isCompleted) {
          completer.complete(earned);
        }
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        if (!isHourlyAdCapReached && !isCooldownActive) {
          unawaited(_preloadRewardedAd());
        }
        debugPrint('[DraftLineAds] Show failed (${error.code}): ${error.message}');
        if (!completer.isCompleted) {
          completer.complete(true);
        }
      },
    );
    ad.show(
      onUserEarnedReward: (_, __) {
        earned = true;
        if (!impressionRecorded) {
          impressionRecorded = true;
          _recordAdImpression();
        }
      },
    );
    return completer.future;
  }

  /// Authorizes free import/export:
  /// - Enforces active 5-minute cooldown first whenever triggered
  /// - Plays a rewarded ad up to 6/hr (or until AdMob caps fill after 3+ ads)
  /// - Grants one export when the cap hits and starts the 5-minute cooldown
  /// - Pro or cold offline state resolves true immediately
  Future<bool> authorizePdfExport() async {
    final count = recentAdImpressionsCount;
    debugPrint(
      '[DraftLineAds] authorizePdfExport isPro=$_isPro init=$_adsInitialized cap=$count/$maxRewardedAdsPerHour cooldown=${isCooldownActive ? cooldownRemainingLabel : 'none'} preloaded=${_preloadedAd != null} inFlight=${_preloadCompleter != null}',
    );
    if (_isPro) return true;

    if (isCooldownActive) {
      debugPrint(
        '[DraftLineAds] Post-cap cooldown active ($cooldownRemainingLabel remaining)',
      );
      return false;
    }

    if (!_adsInitialized) return true;

    if (count >= maxRewardedAdsPerHour) {
      _nextFreeExportAllowedAt = DateTime.now().add(postCapCooldown);
      unawaited(_saveProState());
      debugPrint(
        '[DraftLineAds] Hourly cap reached; export granted & 5m cooldown started',
      );
      return true;
    }

    final readyAd = _preloadedAd;
    if (readyAd != null) {
      _preloadedAd = null;
      return _showRewardedAd(readyAd);
    }

    final fetchedAd = await _preloadRewardedAd().timeout(
      const Duration(seconds: 25),
      onTimeout: () {
        debugPrint('[DraftLineAds] Timed out waiting 25s for ad');
        return null;
      },
    );
    if (fetchedAd == null) {
      if (recentAdImpressionsCount >= _minAdsBeforeNoFillCap) {
        _nextFreeExportAllowedAt = DateTime.now().add(postCapCooldown);
        unawaited(_saveProState());
        debugPrint(
          '[DraftLineAds] AdMob fill cap reached at $recentAdImpressionsCount ads; 5m cooldown started',
        );
      }
      return true;
    }
    if (identical(_preloadedAd, fetchedAd)) {
      _preloadedAd = null;
    }
    return _showRewardedAd(fetchedAd);
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _preloadedAd?.dispose();
    _purchaseSub?.cancel();
    super.dispose();
  }
}
