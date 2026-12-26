// ignore_for_file: file_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/common/widgets/custom_button.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/services/device_identity_service.dart';
import 'package:msollaally/core/services/firebase_messaging_service.dart';
import 'package:msollaally/feature/auth/login/login_page/controller/login_controller.dart';
import 'package:msollaally/feature/auth/service/auth_service.dart';
import 'package:url_launcher/url_launcher.dart';

/// Self-Service OTP Device Transfer screen (`AppRoute.removeScreen`).
/// Verifies the 6-digit SMS OTP via `POST /auth/device-switch/verify`, revokes
/// the old device session, preserves the student's subscription & quotas, and
/// logs into the new device.
class RemoveScreen extends StatefulWidget {
  const RemoveScreen({super.key});

  @override
  State<RemoveScreen> createState() => _RemoveScreenState();
}

class _RemoveScreenState extends State<RemoveScreen> {
  final List<TextEditingController> _otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  Timer? _timer;
  int _secondsRemaining = 60;
  bool _isVerifying = false;
  bool _isResending = false;

  late String _phoneNumber;
  late String _password;
  String? _newDeviceId;
  String? _boundDeviceModel;
  int? _remainingInWindow;
  int? _remainingInYear;
  late String _contactSupport;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments is Map
        ? Map<String, dynamic>.from(Get.arguments as Map)
        : const <String, dynamic>{};

    _phoneNumber = (args['phoneNumber'] ?? '').toString();
    _password = (args['password'] ?? '').toString();
    _newDeviceId = args['newDeviceId']?.toString();
    _boundDeviceModel = args['boundDeviceModel']?.toString();
    _remainingInWindow = _toInt(args['remainingInWindow']);
    _remainingInYear = _toInt(args['remainingInYear']);
    _contactSupport = (args['contactSupport'] ?? '+255767856318').toString();

    _startCountdown();
  }

  int? _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() {
      _secondsRemaining = 60;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() {
          _secondsRemaining = 0;
        });
      } else {
        setState(() {
          _secondsRemaining--;
        });
      }
    });
  }

  String get _maskedPhone {
    if (_phoneNumber.length <= 4) return _phoneNumber;
    final prefix = _phoneNumber.substring(
      0,
      _phoneNumber.length >= 4 ? 4 : 2,
    );
    final suffix = _phoneNumber.substring(_phoneNumber.length - 3);
    return '$prefix*****$suffix';
  }

  String get _formattedTimer {
    final mins = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final secs = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Future<void> _resendOtp() async {
    if (_isResending || _secondsRemaining > 0) return;
    if (_phoneNumber.isEmpty || _password.isEmpty) {
      EasyLoading.showError('Missing login credentials. Please go back and try again.');
      return;
    }

    try {
      setState(() {
        _isResending = true;
      });
      final deviceId =
          _newDeviceId ?? await DeviceIdentityService.getOrCreateDeviceId();
      final resp = await AuthService.requestDeviceSwitchOtp(
        phoneNumber: _phoneNumber,
        password: _password,
        newDeviceId: deviceId,
      );
      if (!mounted) return;
      setState(() {
        _remainingInWindow =
            _toInt(resp['remainingInWindow']) ?? _remainingInWindow;
        _remainingInYear = _toInt(resp['remainingInYear']) ?? _remainingInYear;
        for (final c in _otpControllers) {
          c.clear();
        }
      });
      _focusNodes.first.requestFocus();
      _startCountdown();
      EasyLoading.showSuccess('A new 6-digit OTP has been sent.');
    } catch (e) {
      EasyLoading.showError(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _isResending = false;
        });
      }
    }
  }

  Future<void> _verifyAndSwitchDevice() async {
    if (_isVerifying) return;

    final otp = _otpControllers.map((c) => c.text.trim()).join();
    if (otp.length != 6) {
      EasyLoading.showError('Please enter the 6-digit verification code.');
      return;
    }

    try {
      setState(() {
        _isVerifying = true;
      });

      final fcmToken = await FirebaseMessagingService.getFcmToken();
      final deviceId =
          _newDeviceId ?? await DeviceIdentityService.getOrCreateDeviceId();

      final response = await AuthService.verifyDeviceSwitch(
        phoneNumber: _phoneNumber,
        otpCode: otp,
        newDeviceId: deviceId,
        fcmToken: fcmToken,
      );

      final loginController = Get.isRegistered<LoginController>()
          ? Get.find<LoginController>()
          : Get.put(LoginController(), permanent: true);

      await loginController.completeLoginSession(
        response,
        successMessage: 'Device switched successfully!',
      );
    } catch (e) {
      EasyLoading.showError(e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  void _handleOtpChanged(int index, String value) {
    // Support multi-digit paste
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '');
      for (int i = 0; i < 6; i++) {
        _otpControllers[i].text = i < digits.length ? digits[i] : '';
      }
      final targetIdx = (digits.length >= 6) ? 5 : digits.length;
      _focusNodes[targetIdx].requestFocus();
      return;
    }

    if (value.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12, top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.black),
                  onPressed: () => Get.back(),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              height: 1,
              color: Colors.grey.shade300,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),
                    Text(
                      'Switch to This Device',
                      style: getTextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter the 6-digit OTP sent to $_maskedPhone to transfer your session. Your previous device${_boundDeviceModel != null && _boundDeviceModel!.isNotEmpty ? ' ($_boundDeviceModel)' : ''} will be logged out immediately.',
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black54,
                        height: 1.4,
                      ),
                    ),
                    if (_remainingInWindow != null ||
                        _remainingInYear != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.blue.shade100),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 18,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Switches remaining: ${_remainingInWindow ?? '-'} this period • ${_remainingInYear ?? '-'} this year',
                                style: getTextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 48,
                          height: 52,
                          child: TextField(
                            controller: _otpControllers[index],
                            focusNode: _focusNodes[index],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            maxLength: 6,
                            style: getTextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: const InputDecoration(
                              counterText: '',
                              filled: true,
                              fillColor: AppColors.ghostWhiteF9FAFB,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.all(
                                  Radius.circular(12),
                                ),
                              ),
                            ),
                            onChanged: (value) =>
                                _handleOtpChanged(index, value),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 18,
                              color: Colors.blueAccent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _formattedTimer,
                              style: const TextStyle(color: Colors.black54),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: _secondsRemaining == 0 && !_isResending
                              ? _resendOtp
                              : null,
                          child: Text(
                            _isResending ? 'Sending...' : 'Resend Code',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: _secondsRemaining == 0
                                  ? AppColors.primaryButtonColor
                                  : Colors.grey,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                    _isVerifying
                        ? const Center(child: CircularProgressIndicator())
                        : CustomButton(
                            text: 'Verify & Switch Device',
                            color: AppColors.primaryButtonColor,
                            onPressed: _verifyAndSwitchDevice,
                          ),
                    const SizedBox(height: 16),
                    Center(
                      child: TextButton.icon(
                        onPressed: () async {
                          final uri = Uri.parse('tel:$_contactSupport');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri);
                          } else {
                            EasyLoading.showInfo('Support: $_contactSupport');
                          }
                        },
                        icon: const Icon(Icons.support_agent_rounded, size: 18),
                        label: Text(
                          'Contact Support ($_contactSupport)',
                          style: getTextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
