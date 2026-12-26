// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/services/device_identity_service.dart';
import 'package:msollaally/core/services/firebase_messaging_service.dart';
import 'package:msollaally/core/services/in_app_purchase_service.dart';
import 'package:msollaally/core/services/plan_upgrade_prompt_service.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/core/services/subscription_plan_service.dart';
import 'package:msollaally/core/services/user_role_service.dart';
import 'package:msollaally/feature/auth/service/auth_service.dart';
import 'package:msollaally/routes/app_route.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginController extends GetxController {
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  final RxBool isPasswordHidden = true.obs;
  final RxBool isLoading = false.obs;
  final RxString fullPhoneNumber = ''.obs;

  final SharedPreferenceHelper _prefHelper = SharedPreferenceHelper();

  void setPhoneNumber(String phone) {
    fullPhoneNumber.value = phone;
    debugPrint('Set: $phone');
  }

  Future<void> login() async {
    final password = passwordController.text.trim();

    if (fullPhoneNumber.value.isEmpty) {
      debugPrint('Phone is empty');
      _showError('Please enter your phone number');
      return;
    }

    if (password.isEmpty) {
      debugPrint('Password is empty');
      _showError('Please enter your password');
      return;
    }
    if (password.length < 6) {
      debugPrint('Password too short');
      _showError('Password must be at least 6 characters');
      return;
    }

    debugPrint('Request sending...');
    debugPrint('phoneNumber: ${fullPhoneNumber.value}');
    debugPrint('password   : $password');

    try {
      isLoading.value = true;
      await PlanUpgradePromptService.clearRevokedBanner();

      final fcmToken = await FirebaseMessagingService.getFcmToken();

      final response = await AuthService.login(
        phoneNumber: fullPhoneNumber.value,
        password: password,
        fcmToken: fcmToken,
      );

      await completeLoginSession(
        response,
        successMessage: 'Logged in successfully',
      );
    } on DeviceAuthException catch (deviceErr) {
      debugPrint('LOGIN DeviceAuthException: ${deviceErr.errorCode}');
      _showDeviceSwitchPrompt(
        deviceErr: deviceErr,
        phoneNumber: fullPhoneNumber.value,
        password: password,
      );
    } catch (e) {
      debugPrint('LOGIN Error !!!');
      debugPrint('    $e');

      EasyLoading.showError(e.toString().replaceAll('Exception: ', ''));
    } finally {
      isLoading.value = false;
    }
  }

  /// Persists tokens, user role, CR status, userId, and routes to the
  /// role-specific home screen. Shared between standard login and OTP device switch.
  Future<void> completeLoginSession(
    Map<String, dynamic> response, {
    String successMessage = 'Logged in successfully',
  }) async {
    final resolvedAccessToken = _extractAccessToken(response);
    final resolvedRefreshToken = _extractRefreshToken(response);
    final resolvedRole = _extractRole(response);
    final resolvedIsCr = _extractIsCr(response);

    await _prefHelper.saveTokens(
      accessToken: resolvedAccessToken,
      refreshToken: resolvedRefreshToken,
    );
    if (fullPhoneNumber.value.isNotEmpty) {
      await _prefHelper.savePhoneNumber(fullPhoneNumber.value);
    }

    await _prefHelper.saveLoginStatus(true);
    await _prefHelper.saveIsCr(resolvedIsCr);
    await _persistRole(resolvedRole);
    await PlanUpgradePromptService.clearRevokedBanner();

    try {
      await AuthService.fetchMeAndStoreUserId();
    } catch (e) {
      debugPrint('FETCH ME Failed: $e');
    }

    try {
      await SubscriptionPlanService.instance.fetchCurrentSubscription();
      await InAppPurchaseService.instance.flushPendingTransactions();
    } catch (e) {
      debugPrint('Subscription sync failed: $e');
    }

    EasyLoading.showSuccess(successMessage);

    final savedRole = await _prefHelper.getSelectedRole();
    _navigateToRoleSpecificScreen(resolvedRole ?? savedRole);
  }

  void _showDeviceSwitchPrompt({
    required DeviceAuthException deviceErr,
    required String phoneNumber,
    required String password,
  }) {
    final ctx = Get.overlayContext ?? Get.context;
    if (ctx == null) {
      EasyLoading.showError(deviceErr.message);
      return;
    }

    final canSwitch =
        deviceErr.errorCode == 'DEVICE_MISMATCH' && deviceErr.canSelfSwitch;
    final supportPhone = (deviceErr.contactSupport?.trim().isNotEmpty == true)
        ? deviceErr.contactSupport!.trim()
        : '+255767856318';

    showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        final isSendingOtp = false.obs;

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
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: canSwitch
                        ? Colors.blue.shade50
                        : Colors.orange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    canSwitch
                        ? Icons.phonelink_setup_rounded
                        : Icons.phonelink_lock_rounded,
                    size: 30,
                    color: canSwitch
                        ? AppColors.primaryButtonColor
                        : Colors.orange.shade800,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  canSwitch
                      ? 'Switch to This Device?'
                      : 'Device Switch Unavailable',
                  textAlign: TextAlign.center,
                  style: getTextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                if (deviceErr.boundDeviceModel != null &&
                    deviceErr.boundDeviceModel!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Active Device: ${deviceErr.boundDeviceModel}',
                      style: getTextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  deviceErr.message,
                  textAlign: TextAlign.center,
                  style: getTextStyle(
                    fontSize: 13.5,
                    color: Colors.grey.shade700,
                    height: 1.45,
                  ),
                ),
                if (deviceErr.remainingInWindow != null ||
                    deviceErr.remainingInYear != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade100),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: Colors.blue.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Remaining switches: ${deviceErr.remainingInWindow ?? '-'} this period • ${deviceErr.remainingInYear ?? '-'} this year. Your subscription & quotas stay intact.',
                            style: getTextStyle(
                              fontSize: 12,
                              color: Colors.blue.shade900,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                if (canSwitch)
                  Obx(
                    () => SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isSendingOtp.value
                            ? null
                            : () async {
                                try {
                                  isSendingOtp.value = true;
                                  final newDeviceId =
                                      await DeviceIdentityService.getOrCreateDeviceId();
                                  final otpResp =
                                      await AuthService.requestDeviceSwitchOtp(
                                        phoneNumber: phoneNumber,
                                        password: password,
                                        newDeviceId: newDeviceId,
                                      );
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  EasyLoading.showSuccess(
                                    'OTP sent to $phoneNumber',
                                  );
                                  Get.toNamed(
                                    AppRoute.removeScreen,
                                    arguments: {
                                      'phoneNumber': phoneNumber,
                                      'password': password,
                                      'newDeviceId': newDeviceId,
                                      'boundDeviceModel':
                                          deviceErr.boundDeviceModel,
                                      'remainingInWindow':
                                          otpResp['remainingInWindow'] ??
                                          deviceErr.remainingInWindow,
                                      'remainingInYear':
                                          otpResp['remainingInYear'] ??
                                          deviceErr.remainingInYear,
                                      'contactSupport': supportPhone,
                                    },
                                  );
                                } on DeviceAuthException catch (switchErr) {
                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  _showDeviceSwitchPrompt(
                                    deviceErr: switchErr,
                                    phoneNumber: phoneNumber,
                                    password: password,
                                  );
                                } catch (err) {
                                  EasyLoading.showError(
                                    err.toString().replaceAll(
                                      'Exception: ',
                                      '',
                                    ),
                                  );
                                } finally {
                                  isSendingOtp.value = false;
                                }
                              },
                        icon: isSendingOtp.value
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.sms_outlined, size: 20),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            isSendingOtp.value
                                ? 'Sending OTP...'
                                : 'Verify via OTP & Switch Device',
                            maxLines: 1,
                            style: getTextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryButtonColor,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: AppColors.primaryButtonColor
                              .withValues(alpha: 0.6),
                          disabledForegroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final uri = Uri.parse('tel:$supportPhone');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        } else {
                          EasyLoading.showInfo('Support: $supportPhone');
                        }
                      },
                      icon: const Icon(Icons.support_agent_rounded, size: 20),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Contact Support ($supportPhone)',
                          maxLines: 1,
                          style: getTextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryButtonColor,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                if (canSwitch)
                  TextButton.icon(
                    onPressed: () async {
                      final uri = Uri.parse('tel:$supportPhone');
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri);
                      } else {
                        EasyLoading.showInfo('Support: $supportPhone');
                      }
                    },
                    icon: const Icon(Icons.support_agent_rounded, size: 16),
                    label: Text(
                      'Need help? Contact Support ($supportPhone)',
                      style: getTextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: TextButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    child: Text(
                      'Cancel',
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
      },
    );
  }

  Future<void> _persistRole(String? role) async {
    if (role == null || role.isEmpty) {
      debugPrint('🔍 PERSIST_ROLE DEBUG - Role is null or empty, skipping');
      return;
    }

    final normalizedRole = role.toLowerCase();
    debugPrint(
      '🔍 PERSIST_ROLE DEBUG - Input role: "$role", normalized: "$normalizedRole"',
    );

    switch (normalizedRole) {
      case 'faculty':
      case 'teacher':
        UserRoleService.selectRole(1);
        break;
      case 'recruiter':
        UserRoleService.selectRole(2);
        break;
      case 'pro_partner':
      case 'propartner':
        UserRoleService.selectRole(3);
        break;
      case 'student':
      default:
        UserRoleService.selectRole(0);
        break;
    }

    debugPrint('🔍 PERSIST_ROLE DEBUG - Role saved successfully');
  }

  String _extractAccessToken(Map<String, dynamic> response) {
    final rootToken = response['accessToken'];
    if (rootToken is String && rootToken.isNotEmpty) {
      return rootToken;
    }

    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final nestedToken = data['accessToken'];
      if (nestedToken is String && nestedToken.isNotEmpty) {
        return nestedToken;
      }
    }

    throw Exception('Access token not found in login response');
  }

  String _extractRefreshToken(Map<String, dynamic> response) {
    final rootToken = response['refreshToken'];
    if (rootToken is String && rootToken.isNotEmpty) {
      return rootToken;
    }

    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final nestedToken = data['refreshToken'];
      if (nestedToken is String && nestedToken.isNotEmpty) {
        return nestedToken;
      }
    }

    throw Exception('Refresh token not found in login response');
  }

  String? _extractRole(Map<String, dynamic> response) {
    debugPrint('🔍 EXTRACT_ROLE DEBUG - Full response: $response');

    final rootRole = response['role'];
    if (rootRole is String && rootRole.isNotEmpty) {
      debugPrint(
        '🔍 EXTRACT_ROLE DEBUG - Found role at root level: "$rootRole"',
      );
      return rootRole;
    }

    final user = response['user'];
    if (user is Map<String, dynamic>) {
      final userRole = user['role'];
      if (userRole is String && userRole.isNotEmpty) {
        debugPrint(
          '🔍 EXTRACT_ROLE DEBUG - Found role in user object: "$userRole"',
        );
        return userRole;
      }
    }

    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final dataRole = data['role'];
      if (dataRole is String && dataRole.isNotEmpty) {
        debugPrint(
          '🔍 EXTRACT_ROLE DEBUG - Found role in data.role: "$dataRole"',
        );
        return dataRole;
      }

      final dataUser = data['user'];
      if (dataUser is Map<String, dynamic>) {
        final nestedRole = dataUser['role'];
        if (nestedRole is String && nestedRole.isNotEmpty) {
          debugPrint(
            '🔍 EXTRACT_ROLE DEBUG - Found role in data.user.role: "$nestedRole"',
          );
          return nestedRole;
        }
      }
    }

    debugPrint(
      '🔍 EXTRACT_ROLE DEBUG - NO ROLE FOUND ANYWHERE! Returning null',
    );
    return null;
  }

  bool _extractIsCr(Map<String, dynamic> response) {
    if (response['isCr'] is bool) {
      return response['isCr'] as bool;
    }
    final user = response['user'];
    if (user is Map<String, dynamic> && user['isCr'] is bool) {
      return user['isCr'] as bool;
    }
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      if (data['isCr'] is bool) {
        return data['isCr'] as bool;
      }
      final dataUser = data['user'];
      if (dataUser is Map<String, dynamic> && dataUser['isCr'] is bool) {
        return dataUser['isCr'] as bool;
      }
    }
    return false;
  }

  /// Navigate to role-specific home screen based on user role
  void _navigateToRoleSpecificScreen(String? userRole) {
    debugPrint('🔍 NAVIGATE DEBUG - USER ROLE RECEIVED: "$userRole"');
    debugPrint(
      '🔍 NAVIGATE DEBUG - Role lowercase: "${userRole?.toLowerCase()}"',
    );

    switch (userRole?.toLowerCase()) {
      case 'faculty':
      case 'teacher':
        debugPrint(
          '🔍 NAVIGATE DEBUG - Matched: TEACHER - Going to teacherHomeScreen',
        );
        Get.offAllNamed(AppRoute.teacherHomeScreen);
        break;
      case 'recruiter':
        debugPrint(
          '🔍 NAVIGATE DEBUG - Matched: RECRUITER - Going to recruiterHomeScreen',
        );
        Get.offAllNamed(AppRoute.recruiterHomeScreen);
        break;
      case 'pro_partner':
      case 'propartner':
        debugPrint(
          '🔍 NAVIGATE DEBUG - Matched: PRO_PARTNER - Going to proPartnersDashboard',
        );
        Get.offAllNamed(AppRoute.proPartnersDashboard);
        break;
      case 'student':
        debugPrint(
          '🔍 NAVIGATE DEBUG - Matched: STUDENT - Going to studentHomeScreen',
        );
        Get.offAllNamed(AppRoute.studentHomeScreen);
        break;
      default:
        debugPrint(
          '🔍 NAVIGATE DEBUG - NO MATCH (default) - Going to studentHomeScreen',
        );
        Get.offAllNamed(AppRoute.studentHomeScreen);
        break;
    }
  }

  /// Error toast helper
  void _showError(String message) {
    EasyLoading.showError(message);
  }

  @override
  void onClose() {
    phoneController.dispose();
    passwordController.dispose();
    super.onClose();
  }
}
