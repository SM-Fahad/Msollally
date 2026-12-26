import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/services/device_identity_service.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/routes/app_route.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Displays standardized `UPGRADE_REQUIRED` and `QUOTA_EXCEEDED` bottom sheets
/// and manages global revoked-session (`401`) logouts with login-screen banners.
class PlanUpgradePromptService {
  PlanUpgradePromptService._();

  static bool _isShowingUpgradeSheet = false;
  static bool _isHandlingSessionRevocation = false;

  /// Reactive banner message displayed on [LoginScreen] after a `401`
  /// session-revoked logout (e.g., when switched to another device).
  static final RxnString revokedSessionBanner = RxnString();

  static Future<void> loadPersistedBanner() async {
    final msg = await SharedPreferenceHelper().getRevokedSessionBanner();
    if (msg != null && msg.isNotEmpty) {
      revokedSessionBanner.value = msg;
    }
  }

  static Future<void> clearRevokedBanner() async {
    revokedSessionBanner.value = null;
    await SharedPreferenceHelper().clearRevokedSessionBanner();
  }

  /// Checks a decoded `403` JSON payload and shows the Upgrade/Quota sheet if
  /// `errorCode` is `UPGRADE_REQUIRED` or `QUOTA_EXCEEDED` (or `upgradeRequired == true`).
  static bool handleForbiddenPayload(Map<String, dynamic> payload) {
    final errorCode =
        (payload['errorCode'] ?? payload['error'] ?? '').toString().trim();

    // Device switch 403 errors are handled directly by the Login / Device Switch flow.
    if (errorCode == 'DEVICE_MISMATCH' ||
        errorCode == 'DEVICE_ID_REQUIRED' ||
        errorCode == 'DEVICE_SWITCH_DISABLED' ||
        errorCode == 'DEVICE_SWITCH_LIMIT_EXCEEDED') {
      return false;
    }

    final upgradeRequired = payload['upgradeRequired'] == true ||
        errorCode == 'UPGRADE_REQUIRED' ||
        errorCode == 'QUOTA_EXCEEDED';

    if (!upgradeRequired) {
      return false;
    }

    final isQuota = errorCode == 'QUOTA_EXCEEDED';
    final rawMsg = payload['message'];
    final message = rawMsg is List
        ? rawMsg.map((e) => e.toString()).join('\n')
        : (rawMsg?.toString() ??
              (isQuota
                  ? 'You have reached your current plan limit. Please upgrade to Premium.'
                  : 'Your current plan does not include this feature. Please upgrade to Premium.'));

    final planName = payload['planName']?.toString();
    final featureKey = payload['featureKey']?.toString();
    final currentUsage = _toInt(payload['currentUsage']);
    final limit = _toInt(payload['limit']);
    final periodType = payload['periodType']?.toString();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      showUpgradePrompt(
        message: message,
        isQuotaExceeded: isQuota,
        planName: planName,
        featureKey: featureKey,
        currentUsage: currentUsage,
        limit: limit,
        periodType: periodType,
      );
    });

    return true;
  }

  static Future<void> showUpgradePrompt({
    required String message,
    bool isQuotaExceeded = false,
    String? planName,
    String? featureKey,
    int? currentUsage,
    int? limit,
    String? periodType,
  }) async {
    if (_isShowingUpgradeSheet) return;
    if (Get.currentRoute == AppRoute.studentupgrade) return;

    final ctx = Get.overlayContext ?? Get.context;
    if (ctx == null) {
      EasyLoading.showInfo(message);
      return;
    }

    EasyLoading.dismiss();
    _isShowingUpgradeSheet = true;

    try {
      await showModalBottomSheet<void>(
        context: ctx,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) {
          return _UpgradePromptBottomSheet(
            message: message,
            isQuotaExceeded: isQuotaExceeded,
            planName: planName,
            featureKey: featureKey,
            currentUsage: currentUsage,
            limit: limit,
            periodType: periodType,
            onUpgrade: () {
              Navigator.of(sheetCtx).pop();
              Get.toNamed(AppRoute.studentupgrade);
            },
          );
        },
      );
    } finally {
      _isShowingUpgradeSheet = false;
    }
  }

  /// Handles `401 Unauthorized` globally (including revoked sessions after a
  /// device transfer or Admin support reset), preserving `persistent_device_id`.
  static Future<void> handleUnauthorizedPayload({
    required String requestPath,
    String? message,
  }) async {
    // Do not intercept public auth endpoints
    if (requestPath.contains('/auth/login') ||
        requestPath.contains('/auth/signup') ||
        requestPath.contains('/auth/device-switch') ||
        requestPath.contains('/auth/verify-otp') ||
        requestPath.contains('/auth/send-otp') ||
        requestPath.contains('/auth/password')) {
      return;
    }

    if (_isHandlingSessionRevocation) return;

    final prefHelper = SharedPreferenceHelper();
    final existingToken = await prefHelper.getAccessToken();
    if (existingToken == null || existingToken.isEmpty) {
      return;
    }

    _isHandlingSessionRevocation = true;

    try {
      final preservedDeviceId = await DeviceIdentityService.getOrCreateDeviceId();
      final lowerMsg = (message ?? '').toLowerCase();
      final isRevoked = lowerMsg.contains('revoked') ||
          lowerMsg.contains('another device') ||
          lowerMsg.contains('switched');

      final bannerMsg = isRevoked
          ? 'You were logged out because your account was switched to another device.'
          : (message != null && message.trim().isNotEmpty
                ? message.trim()
                : 'Your session expired. Please log in again.');

      final prefs = await SharedPreferences.getInstance();
      final savedRole = prefs.getString('selected_role');
      await prefHelper.clearAuthSession();
      await prefHelper.saveLoginStatus(false);
      await prefs.setString(DeviceIdentityService.prefKey, preservedDeviceId);
      if (savedRole != null && savedRole.isNotEmpty) {
        await prefs.setString('selected_role', savedRole);
      }

      if (isRevoked) {
        revokedSessionBanner.value = bannerMsg;
        await prefHelper.saveRevokedSessionBanner(bannerMsg);
      }

      EasyLoading.dismiss();
      EasyLoading.showToast(
        isRevoked ? '⚠️ $bannerMsg' : '⚠️ Session expired. Please log in again.',
        duration: const Duration(seconds: 4),
        toastPosition: EasyLoadingToastPosition.top,
      );

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.currentRoute != AppRoute.loginScreen) {
          Get.offAllNamed(AppRoute.loginScreen);
        }
      });
    } finally {
      Future.delayed(const Duration(seconds: 2), () {
        _isHandlingSessionRevocation = false;
      });
    }
  }

  static int? _toInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.toInt();
    return int.tryParse(val?.toString() ?? '');
  }
}

class _UpgradePromptBottomSheet extends StatelessWidget {
  final String message;
  final bool isQuotaExceeded;
  final String? planName;
  final String? featureKey;
  final int? currentUsage;
  final int? limit;
  final String? periodType;
  final VoidCallback onUpgrade;

  const _UpgradePromptBottomSheet({
    required this.message,
    required this.isQuotaExceeded,
    this.planName,
    this.featureKey,
    this.currentUsage,
    this.limit,
    this.periodType,
    required this.onUpgrade,
  });

  @override
  Widget build(BuildContext context) {
    final hasQuotaNumbers =
        isQuotaExceeded && currentUsage != null && limit != null && limit! > 0;
    final normalizedPeriod = (periodType ?? '').toLowerCase().trim();

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: isQuotaExceeded
                    ? Colors.amber.shade50
                    : AppColors.mintCreamF6FCF8,
                shape: BoxShape.circle,
              ),
              child: Icon(
                isQuotaExceeded
                    ? Icons.speed_rounded
                    : Icons.workspace_premium_rounded,
                size: 32,
                color: isQuotaExceeded
                    ? Colors.amber.shade800
                    : AppColors.mediumSeaGreen57C773,
              ),
            ),
            const SizedBox(height: 14),
            if (planName != null && planName!.trim().isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Current Plan: $planName',
                  style: getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            Text(
              isQuotaExceeded ? 'Plan Limit Reached' : 'Upgrade Required',
              textAlign: TextAlign.center,
              style: getTextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: getTextStyle(
                fontSize: 14,
                color: Colors.grey.shade700,
                height: 1.45,
              ),
            ),
            if (hasQuotaNumbers) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          normalizedPeriod.isEmpty
                              ? 'Usage'
                              : '${normalizedPeriod[0].toUpperCase()}${normalizedPeriod.substring(1)} Usage',
                          style: getTextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.amber.shade900,
                          ),
                        ),
                        Text(
                          '$currentUsage / $limit used',
                          style: getTextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (currentUsage! / limit!).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: Colors.amber.shade100,
                        color: Colors.amber.shade800,
                      ),
                    ),
                    if (normalizedPeriod == 'daily') ...[
                      const SizedBox(height: 6),
                      Text(
                        'Daily quotas reset at 00:00 EAT (UTC+3).',
                        style: getTextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 60,
              child: ElevatedButton.icon(
                onPressed: onUpgrade,
                icon: const Icon(Icons.bolt_rounded, size: 20),
                label: Text(
                  'Upgrade to Premium',
                  style: getTextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.mediumSeaGreen57C773,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Maybe Later',
                  style: getTextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
