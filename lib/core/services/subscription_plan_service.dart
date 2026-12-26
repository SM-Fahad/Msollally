import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/plan_upgrade_prompt_service.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';

/// Global reactive service that syncs `GET /subscriptions/me` and exposes
/// dynamic plan permissions, limits, and periods for proactive UI gating.
class SubscriptionPlanService extends GetxService {
  static SubscriptionPlanService get instance =>
      Get.isRegistered<SubscriptionPlanService>()
      ? Get.find<SubscriptionPlanService>()
      : Get.put<SubscriptionPlanService>(
          SubscriptionPlanService(),
          permanent: true,
        );

  final RxBool isLoading = false.obs;
  final RxBool hasLoaded = false.obs;

  final RxnInt planId = RxnInt();
  final RxString planName = 'Free'.obs;
  final RxBool isPremium = false.obs;
  final RxBool isTrial = false.obs;
  final RxBool isTrialActive = false.obs;
  final Rxn<DateTime> premiumUntil = Rxn<DateTime>();
  final RxString activeProvider = ''.obs;
  final RxBool autoRenew = false.obs;
  final Rxn<DateTime> gracePeriodEndsAt = Rxn<DateTime>();
  final RxBool canManageInStore = false.obs;
  final RxBool canPurchaseNewPlan = true.obs;

  String get formattedPremiumUntil {
    final dt = premiumUntil.value;
    if (dt == null) return '';
    return DateFormat('MMM d, yyyy').format(dt.toLocal());
  }

  final RxMap<String, dynamic> planFeatures = <String, dynamic>{}.obs;
  final RxMap<String, dynamic> planConfiguration = <String, dynamic>{}.obs;

  @override
  void onInit() {
    super.onInit();
    fetchCurrentSubscription();
  }

  /// Refreshes `/subscriptions/me`. Call on app launch, after login/device switch,
  /// after trial claim/purchase, and on `SUBSCRIPTION_TRIAL_*` notifications.
  Future<void> fetchCurrentSubscription() async {
    final token = await SharedPreferenceHelper().getAccessToken();
    if (token == null || token.isEmpty) {
      return;
    }

    if (isLoading.value) return;

    try {
      isLoading.value = true;
      final response = await http.get(
        Uri.parse(Urls.mySubscription),
        headers: {'accept': '*/*', 'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          _applySubscriptionPayload(decoded);
        }
      }
    } catch (e) {
      debugPrint('SubscriptionPlanService fetch error: $e');
    } finally {
      isLoading.value = false;
    }
  }

  void _applySubscriptionPayload(Map<String, dynamic> payload) {
    final data = payload['data'] is Map<String, dynamic>
        ? payload['data'] as Map<String, dynamic>
        : payload;
    final plan = data['plan'] is Map<String, dynamic>
        ? data['plan'] as Map<String, dynamic>
        : const <String, dynamic>{};

    planId.value = _readInt(plan['id'] ?? data['planId']);
    planName.value = (plan['name'] ?? data['planName'] ?? 'Free').toString();
    isPremium.value = data['isPremium'] == true;
    final trialActive =
        data['isTrialActive'] == true ||
        data['isTrial'] == true ||
        plan['is_trial'] == true ||
        plan['isTrial'] == true;
    isTrial.value = trialActive;
    isTrialActive.value = data['isTrialActive'] == true || trialActive;

    final rawUntil =
        data['premiumUntil'] ?? data['expiresAt'] ?? data['trialEndsAt'];
    premiumUntil.value = rawUntil != null
        ? DateTime.tryParse(rawUntil.toString())
        : null;

    final provider = (data['activeProvider'] ?? data['provider'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    activeProvider.value = provider;
    autoRenew.value = data['autoRenew'] == true;

    final rawGrace = data['gracePeriodEndsAt'];
    gracePeriodEndsAt.value = rawGrace != null
        ? DateTime.tryParse(rawGrace.toString())
        : null;

    if (data.containsKey('canManageInStore')) {
      canManageInStore.value = data['canManageInStore'] == true;
    } else {
      canManageInStore.value =
          provider == 'apple_iap' || provider == 'google_play';
    }

    if (data.containsKey('canPurchaseNewPlan')) {
      canPurchaseNewPlan.value = data['canPurchaseNewPlan'] == true;
    } else {
      canPurchaseNewPlan.value = !isPremium.value || isTrialActive.value;
    }

    final rawFeatures =
        plan['planFeatures'] ?? data['planFeatures'] ?? const <String, dynamic>{};
    final rawConfig =
        plan['planConfiguration'] ??
        plan['configuration'] ??
        data['configuration'] ??
        const <String, dynamic>{};

    planFeatures.assignAll(
      rawFeatures is Map
          ? Map<String, dynamic>.from(rawFeatures)
          : const <String, dynamic>{},
    );
    planConfiguration.assignAll(
      rawConfig is Map
          ? Map<String, dynamic>.from(rawConfig)
          : const <String, dynamic>{},
    );

    hasLoaded.value = true;
  }

  bool _readBool(String key, {bool defaultIfMissing = true}) {
    if (planFeatures.containsKey(key)) {
      return planFeatures[key] == true;
    }
    if (planConfiguration.containsKey(key)) {
      return planConfiguration[key] == true;
    }
    return defaultIfMissing;
  }

  int _readLimit(String key) {
    final val = planFeatures[key] ?? planConfiguration[key];
    return _readInt(val) ?? 0;
  }

  String _readPeriod(String key, {String fallback = ''}) {
    final val = planFeatures[key] ?? planConfiguration[key];
    return val?.toString().trim() ?? fallback;
  }

  static int? _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  // ─── Fursa Zone ──────────────────────────────────────────────────────────
  bool get canAccessFursaZone => _readBool('accessFursaZone');
  bool get canRegisterFursaZone => _readBool('registerFursaZone');

  // ─── CV Maker ────────────────────────────────────────────────────────────
  bool get canCreateAndDownloadCv => _readBool('createAndDownloadCV');
  bool get isCvWatermarkEnabled =>
      _readBool('cvWatermarkEnabled', defaultIfMissing: false);
  bool get hasCvPremiumTemplates =>
      _readBool('cvPremiumTemplates', defaultIfMissing: true);

  // ─── Task Creator ────────────────────────────────────────────────────────
  bool get canCreateTasks => _readBool('createTasks');
  int get taskCreationLimit => _readLimit('taskCreationLimit');
  String get taskCreationPeriod => _readPeriod('taskCreationPeriod');

  // ─── Gigs ────────────────────────────────────────────────────────────────
  bool get canCreateGigs => _readBool('createGigs');
  int get createGigsLimit => _readLimit('createGigsLimit');
  String get createGigsPeriod => _readPeriod('createGigsPeriod');

  // ─── AI & Academic Features ──────────────────────────────────────────────
  bool get canUseAiChat => _readBool('aiChat');
  String get aiQueryPeriod => _readPeriod('aiQueryPeriod');
  String get aiChatPeriod => _readPeriod('aiChatPeriod');
  bool get canUseAiExamQuizGen => _readBool('aiExamQuizGeneration');
  int get aiExamQuizGenLimit => _readLimit('aiExamQuizGenerationLimit');

  /// Checks a boolean plan permission and opens the Upgrade prompt if locked.
  bool guardPermission({
    required bool allowed,
    required String featureKey,
    required String message,
  }) {
    if (allowed) return true;
    PlanUpgradePromptService.showUpgradePrompt(
      message: message,
      isQuotaExceeded: false,
      planName: planName.value,
      featureKey: featureKey,
    );
    return false;
  }

  /// Returns true if [notificationType] is one of the trial lifecycle events.
  static bool isSubscriptionLifecycleEvent(String? notificationType) {
    if (notificationType == null || notificationType.isEmpty) return false;
    final upper = notificationType.trim().toUpperCase();
    return upper == 'SUBSCRIPTION_TRIAL_STARTED' ||
        upper == 'SUBSCRIPTION_TRIAL_EXPIRING' ||
        upper == 'SUBSCRIPTION_TRIAL_EXPIRED' ||
        upper.startsWith('SUBSCRIPTION_');
  }
}
