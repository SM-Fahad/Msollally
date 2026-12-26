import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/core/services/subscription_plan_service.dart';
import 'package:msollaally/feature/student/create_task/model/student_create_task_upgrade_model.dart';
import 'package:url_launcher/url_launcher.dart';

/// Unified In-App Purchase orchestrator for:
/// - iOS: Apple StoreKit 2 -> `POST /subscriptions/iap/apple/verify` -> `transaction.finish()`
/// - Android: Google Play Billing -> `POST /subscriptions/iap/google/verify` (auto-acknowledged by backend)
class InAppPurchaseService extends GetxService {
  static const MethodChannel _channel = MethodChannel('msollaally/iap');

  static InAppPurchaseService get instance =>
      Get.isRegistered<InAppPurchaseService>()
      ? Get.find<InAppPurchaseService>()
      : Get.put<InAppPurchaseService>(InAppPurchaseService(), permanent: true);

  final RxBool isPurchasing = false.obs;
  final RxBool isRestoring = false.obs;

  final Set<String> _verifyingKeys = <String>{};
  final List<Map<String, dynamic>> _pendingUpdatesBeforeLogin =
      <Map<String, dynamic>>[];

  @override
  void onInit() {
    super.onInit();
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      _channel.setMethodCallHandler(_handleNativeMethodCall);
    }
  }

  Future<dynamic> _handleNativeMethodCall(MethodCall call) async {
    if (call.method == 'onTransactionUpdate' && call.arguments is Map) {
      final payload = Map<String, dynamic>.from(call.arguments as Map);
      await _processBackgroundTransactionUpdate(payload);
    }
    return null;
  }

  Future<void> flushPendingTransactions() async {
    if (_pendingUpdatesBeforeLogin.isEmpty) return;
    final token = await SharedPreferenceHelper().getAccessToken();
    if (token == null || token.isEmpty) return;

    final copy = List<Map<String, dynamic>>.from(_pendingUpdatesBeforeLogin);
    _pendingUpdatesBeforeLogin.clear();
    for (final item in copy) {
      await _processBackgroundTransactionUpdate(item);
    }
  }

  Future<void> _processBackgroundTransactionUpdate(
    Map<String, dynamic> payload,
  ) async {
    final token = await SharedPreferenceHelper().getAccessToken();
    if (token == null || token.isEmpty) {
      _pendingUpdatesBeforeLogin.add(payload);
      return;
    }

    final platform = (payload['platform'] ?? '').toString().toLowerCase();
    try {
      if (platform == 'ios' || Platform.isIOS) {
        final txId = (payload['transactionId'] ?? '').toString();
        final jws = (payload['signedTransactionInfo'] ?? '').toString();
        final prodId = (payload['productId'] ?? '').toString();
        final isSandbox = payload['isSandbox'] == true;
        if (txId.isEmpty || jws.isEmpty) return;

        final ok = await _verifyAppleWithBackend(
          transactionId: txId,
          signedTransactionInfo: jws,
          productId: prodId,
          isSandbox: isSandbox,
          silent: true,
        );
        if (ok) {
          await _finishAppleTransaction(txId);
          await SubscriptionPlanService.instance.fetchCurrentSubscription();
        }
      } else if (platform == 'android' || Platform.isAndroid) {
        final prodId = (payload['productId'] ?? '').toString();
        final purchaseToken = (payload['purchaseToken'] ?? '').toString();
        if (prodId.isEmpty || purchaseToken.isEmpty) return;

        final ok = await _verifyGoogleWithBackend(
          productId: prodId,
          purchaseToken: purchaseToken,
          silent: true,
        );
        if (ok) {
          await SubscriptionPlanService.instance.fetchCurrentSubscription();
        }
      }
    } catch (e) {
      debugPrint('Background IAP verification error: $e');
    }
  }

  /// Queries StoreKit 2 (iOS) or Google Play Billing (Android) for localized
  /// display prices and binds them reactively to each [PriceOption].
  Future<void> loadStorePricesForPlans(
    List<StudentCreateTaskUpgradeModel> plans,
  ) async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return;

    final allPrices = plans.expand((p) => p.priceOptions).toList();
    if (allPrices.isEmpty) return;

    try {
      if (Platform.isIOS) {
        final appleIds = allPrices
            .map((p) => p.appleProductId)
            .whereType<String>()
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList();
        if (appleIds.isEmpty) return;

        final rawResult = await _channel.invokeMethod<List<dynamic>>(
          'queryProducts',
          {'productIds': appleIds},
        );
        if (rawResult == null) return;

        final priceByProductId = <String, String>{};
        for (final entry in rawResult.whereType<Map>()) {
          final id = entry['productId']?.toString() ?? '';
          final displayPrice = entry['displayPrice']?.toString() ?? '';
          if (id.isNotEmpty && displayPrice.isNotEmpty) {
            priceByProductId[id] = displayPrice;
          }
        }

        for (final option in allPrices) {
          final id = option.appleProductId;
          if (id != null && priceByProductId.containsKey(id)) {
            option.storeDisplayPrice.value = priceByProductId[id];
          }
        }
      } else if (Platform.isAndroid) {
        final googleProducts = allPrices
            .where(
              (p) => p.googleProductId != null && p.googleProductId!.isNotEmpty,
            )
            .map(
              (p) => <String, String?>{
                'productId': p.googleProductId,
                'basePlanId': p.googleBasePlanId,
              },
            )
            .toList();
        if (googleProducts.isEmpty) return;

        final rawResult = await _channel.invokeMethod<List<dynamic>>(
          'queryProducts',
          {'googleProducts': googleProducts},
        );
        if (rawResult == null) return;

        for (final entry in rawResult.whereType<Map>()) {
          final prodId = entry['productId']?.toString() ?? '';
          final basePlanId = entry['basePlanId']?.toString() ?? '';
          final displayPrice = entry['displayPrice']?.toString() ?? '';
          if (prodId.isEmpty || displayPrice.isEmpty) continue;

          for (final option in allPrices) {
            if (option.googleProductId != prodId) continue;
            final optBase = option.googleBasePlanId ?? '';
            if (optBase.isEmpty || optBase == basePlanId) {
              option.storeDisplayPrice.value = displayPrice;
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Store product price query skipped/failed: $e');
    }
  }

  /// Launches native StoreKit 2 (iOS) or Google Play Billing (Android) purchase,
  /// verifies with the backend, finishes the transaction, and refreshes `/subscriptions/me`.
  Future<bool> purchasePlanPrice(PriceOption priceOption) async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) {
      EasyLoading.showError(
        'In-app subscriptions are only available on iOS and Android devices.',
      );
      return false;
    }

    final planService = SubscriptionPlanService.instance;
    if (!planService.canPurchaseNewPlan.value) {
      final until = planService.formattedPremiumUntil;
      EasyLoading.showInfo(
        until.isNotEmpty
            ? 'Your Premium Plan is currently active until $until.'
            : 'Your Premium Plan is currently active.',
      );
      return false;
    }

    if (isPurchasing.value) return false;

    final pref = SharedPreferenceHelper();
    final token = await pref.getAccessToken();
    if (token == null || token.isEmpty) {
      EasyLoading.showError('Please log in to subscribe.');
      return false;
    }
    final userId = await pref.getUserId();

    try {
      isPurchasing.value = true;

      if (Platform.isIOS) {
        final appleId = priceOption.appleProductId?.trim() ?? '';
        if (appleId.isEmpty) {
          EasyLoading.showError(
            'This plan is not available for App Store purchase right now.',
          );
          return false;
        }

        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'purchase',
          {
            'productId': appleId,
            if (userId != null && userId.isNotEmpty) 'appAccountToken': userId,
          },
        );
        if (raw == null) return false;

        final result = Map<String, dynamic>.from(raw);
        final status = (result['status'] ?? '').toString();

        if (status == 'cancelled') {
          return false;
        }
        if (status == 'pending') {
          EasyLoading.showInfo(
            'Purchase is pending approval. Your subscription will activate automatically once approved.',
          );
          return false;
        }
        if (status == 'purchased') {
          final txId = (result['transactionId'] ?? '').toString();
          final jws = (result['signedTransactionInfo'] ?? '').toString();
          final prodId = (result['productId'] ?? appleId).toString();
          final isSandbox = result['isSandbox'] == true;

          EasyLoading.show(status: 'Activating subscription...');
          final verified = await _verifyAppleWithBackend(
            transactionId: txId,
            signedTransactionInfo: jws,
            productId: prodId,
            isSandbox: isSandbox,
          );
          EasyLoading.dismiss();

          if (verified) {
            await _finishAppleTransaction(txId);
            await planService.fetchCurrentSubscription();
            EasyLoading.showSuccess('Premium subscription activated!');
            return true;
          }
        }
        return false;
      } else {
        final googleId = priceOption.googleProductId?.trim() ?? '';
        if (googleId.isEmpty) {
          EasyLoading.showError(
            'This plan is not available on Google Play right now.',
          );
          return false;
        }

        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'purchase',
          {
            'productId': googleId,
            if (priceOption.googleBasePlanId != null)
              'basePlanId': priceOption.googleBasePlanId,
            if (userId != null && userId.isNotEmpty) 'appAccountToken': userId,
          },
        );
        if (raw == null) return false;

        final result = Map<String, dynamic>.from(raw);
        final status = (result['status'] ?? '').toString();

        if (status == 'cancelled') {
          return false;
        }
        if (status == 'pending') {
          EasyLoading.showInfo(
            'Payment is pending confirmation on Google Play. Your plan will unlock once confirmed.',
          );
          return false;
        }
        if (status == 'purchased') {
          final prodId = (result['productId'] ?? googleId).toString();
          final purchaseToken = (result['purchaseToken'] ?? '').toString();

          EasyLoading.show(status: 'Activating subscription...');
          final verified = await _verifyGoogleWithBackend(
            productId: prodId,
            purchaseToken: purchaseToken,
          );
          EasyLoading.dismiss();

          if (verified) {
            await planService.fetchCurrentSubscription();
            EasyLoading.showSuccess('Premium subscription activated!');
            return true;
          }
        }
        return false;
      }
    } on PlatformException catch (e) {
      EasyLoading.dismiss();
      EasyLoading.showError(e.message ?? 'Store purchase could not be completed.');
      return false;
    } catch (e) {
      EasyLoading.dismiss();
      EasyLoading.showError(e.toString().replaceFirst('Exception: ', ''));
      return false;
    } finally {
      isPurchasing.value = false;
    }
  }

  /// Syncs active store entitlements from App Store / Google Play and verifies
  /// them with the backend (surfacing `403 Forbidden` if bound to another account).
  Future<bool> restorePurchases() async {
    if (kIsWeb || (!Platform.isIOS && !Platform.isAndroid)) return false;
    if (isRestoring.value) return false;

    final token = await SharedPreferenceHelper().getAccessToken();
    if (token == null || token.isEmpty) {
      EasyLoading.showError('Please log in to restore purchases.');
      return false;
    }

    try {
      isRestoring.value = true;
      EasyLoading.show(status: 'Restoring purchases...');

      final rawList = await _channel.invokeMethod<List<dynamic>>(
        'restorePurchases',
      );

      if (rawList == null || rawList.isEmpty) {
        await SubscriptionPlanService.instance.fetchCurrentSubscription();
        EasyLoading.dismiss();
        EasyLoading.showInfo('No active store subscriptions found to restore.');
        return false;
      }

      bool anyRestored = false;
      String? lastError;

      for (final item in rawList.whereType<Map>()) {
        final map = Map<String, dynamic>.from(item);
        if (Platform.isIOS) {
          final txId = (map['transactionId'] ?? '').toString();
          final jws = (map['signedTransactionInfo'] ?? '').toString();
          final prodId = (map['productId'] ?? '').toString();
          final isSandbox = map['isSandbox'] == true;
          if (txId.isEmpty || jws.isEmpty) continue;

          try {
            final ok = await _verifyAppleWithBackend(
              transactionId: txId,
              signedTransactionInfo: jws,
              productId: prodId,
              isSandbox: isSandbox,
              rethrowOnFailure: true,
            );
            if (ok) {
              anyRestored = true;
              await _finishAppleTransaction(txId);
            }
          } catch (err) {
            lastError = err.toString().replaceFirst('Exception: ', '');
          }
        } else if (Platform.isAndroid) {
          final prodId = (map['productId'] ?? '').toString();
          final purchaseToken = (map['purchaseToken'] ?? '').toString();
          if (prodId.isEmpty || purchaseToken.isEmpty) continue;

          try {
            final ok = await _verifyGoogleWithBackend(
              productId: prodId,
              purchaseToken: purchaseToken,
              rethrowOnFailure: true,
            );
            if (ok) {
              anyRestored = true;
            }
          } catch (err) {
            lastError = err.toString().replaceFirst('Exception: ', '');
          }
        }
      }

      await SubscriptionPlanService.instance.fetchCurrentSubscription();
      EasyLoading.dismiss();

      if (anyRestored) {
        EasyLoading.showSuccess('Purchases restored successfully!');
        return true;
      }

      EasyLoading.showError(
        lastError ?? 'Could not restore subscription for this account.',
      );
      return false;
    } on PlatformException catch (e) {
      EasyLoading.dismiss();
      EasyLoading.showError(e.message ?? 'Failed to restore purchases.');
      return false;
    } catch (e) {
      EasyLoading.dismiss();
      EasyLoading.showError(e.toString().replaceFirst('Exception: ', ''));
      return false;
    } finally {
      isRestoring.value = false;
    }
  }

  /// Opens native App Store / Google Play subscription management UI.
  Future<void> openManageSubscriptions({String? googleProductId}) async {
    if (!kIsWeb && (Platform.isIOS || Platform.isAndroid)) {
      try {
        final opened = await _channel.invokeMethod<bool>(
          'showManageSubscriptions',
          {if (googleProductId != null) 'productId': googleProductId},
        );
        if (opened == true) return;
      } catch (_) {}
    }

    final fallbackUrl = Platform.isIOS
        ? 'https://apps.apple.com/account/subscriptions'
        : 'https://play.google.com/store/account/subscriptions';
    final uri = Uri.parse(fallbackUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<bool> _verifyAppleWithBackend({
    required String transactionId,
    required String signedTransactionInfo,
    required String productId,
    required bool isSandbox,
    bool silent = false,
    bool rethrowOnFailure = false,
  }) async {
    final dedupeKey = 'ios:$transactionId';
    if (_verifyingKeys.contains(dedupeKey)) return false;
    _verifyingKeys.add(dedupeKey);

    try {
      final token = await SharedPreferenceHelper().getAccessToken();
      if (token == null || token.isEmpty) return false;

      final response = await http.post(
        Uri.parse(Urls.verifyAppleIap),
        headers: {
          'accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'transactionId': transactionId,
          'signedTransactionInfo': signedTransactionInfo,
          'productId': productId,
          'isSandbox': isSandbox,
        }),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }

      final msg = _extractBackendMessage(
        response.body,
        fallback: response.statusCode == 403
            ? 'This Apple subscription is already linked to another LinkYetu account.'
            : 'Unable to verify App Store purchase.',
      );
      if (rethrowOnFailure) throw Exception(msg);
      if (!silent) EasyLoading.showError(msg);
      return false;
    } finally {
      _verifyingKeys.remove(dedupeKey);
    }
  }

  Future<bool> _verifyGoogleWithBackend({
    required String productId,
    required String purchaseToken,
    bool silent = false,
    bool rethrowOnFailure = false,
  }) async {
    final dedupeKey = 'android:$purchaseToken';
    if (_verifyingKeys.contains(dedupeKey)) return false;
    _verifyingKeys.add(dedupeKey);

    try {
      final token = await SharedPreferenceHelper().getAccessToken();
      if (token == null || token.isEmpty) return false;

      final response = await http.post(
        Uri.parse(Urls.verifyGoogleIap),
        headers: {
          'accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'productId': productId,
          'purchaseToken': purchaseToken,
        }),
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return true;
      }

      final msg = _extractBackendMessage(
        response.body,
        fallback: response.statusCode == 403
            ? 'This Google Play subscription is already linked to another LinkYetu account.'
            : 'Unable to verify Google Play purchase.',
      );
      if (rethrowOnFailure) throw Exception(msg);
      if (!silent) EasyLoading.showError(msg);
      return false;
    } finally {
      _verifyingKeys.remove(dedupeKey);
    }
  }

  Future<void> _finishAppleTransaction(String transactionId) async {
    try {
      await _channel.invokeMethod('finishTransaction', {
        'transactionId': transactionId,
      });
    } catch (e) {
      debugPrint('Failed to finish Apple transaction $transactionId: $e');
    }
  }

  String _extractBackendMessage(String rawBody, {required String fallback}) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map) {
        final rawMsg = decoded['message'];
        if (rawMsg is List && rawMsg.isNotEmpty) {
          return rawMsg.map((e) => e.toString()).join('\n');
        }
        if (rawMsg != null && rawMsg.toString().trim().isNotEmpty) {
          return rawMsg.toString();
        }
      }
    } catch (_) {}
    return fallback;
  }
}
