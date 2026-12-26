import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:http/http.dart' as http;
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/core/services/subscription_plan_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../controller/student_create_task_controller.dart';
import '../model/student_create_task_upgrade_model.dart';

/// Selcom checkout (Card + Mobile Money) for `POST /subscriptions/purchase`.
///
/// Available on **Android only** ([isAvailable]). iOS stays Apple IAP-only to
/// comply with App Store Guideline 3.1.1.
/// (`wallet_push` & `web` channels) and 3-second polling on
/// `GET /subscriptions/payments/:orderId/status`.
///
/// Completely tree-shaken out of Release/Profile App Store & Play Store builds.
class SelcomCheckoutSheet extends StatefulWidget {
  final StudentCreateTaskUpgradeModel plan;
  final PriceOption priceOption;
  final StudentCreateTaskController controller;

  const SelcomCheckoutSheet({
    super.key,
    required this.plan,
    required this.priceOption,
    required this.controller,
  });

  static Future<void> show(
    BuildContext context, {
    required StudentCreateTaskUpgradeModel plan,
    required PriceOption priceOption,
    required StudentCreateTaskController controller,
  }) async {
    if (!isAvailable) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SelcomCheckoutSheet(
        plan: plan,
        priceOption: priceOption,
        controller: controller,
      ),
    );
  }

  /// Selcom is offered on Android only (never on iOS / web).
  static bool get isAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  State<SelcomCheckoutSheet> createState() =>
      _SelcomCheckoutSheetState();
}

class _SelcomCheckoutSheetState extends State<SelcomCheckoutSheet> {
  final TextEditingController _phoneController = TextEditingController();
  String _selectedChannel = 'web'; // 'web' or 'wallet_push'

  bool _isSubmitting = false;
  bool _isPolling = false;
  String? _orderId;
  String? _paymentUrl;
  String? _pushStatus;
  String _orderStatus = '';
  String? _errorText;
  int _pollAttempts = 0;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _prefillSavedPhone();
  }

  Future<void> _prefillSavedPhone() async {
    final saved = await SharedPreferenceHelper().getSavedPhoneNumber();
    if (saved == null || saved.trim().isEmpty || !mounted) return;
    // Only prefill when the saved login number is a valid Tanzanian mobile
    // number — Selcom rejects foreign numbers (e.g. +880…, +91…).
    final tz = _normalizeSelcomPhone(saved.trim());
    if (tz != null) {
      _phoneController.text = tz;
    }
  }

  /// Normalizes a Tanzanian mobile number to the `0XXXXXXXXX` local format
  /// expected by `POST /subscriptions/purchase` (e.g. `0712345678`).
  ///
  /// Accepts `0712345678`, `712345678`, `255712345678`, `+255712345678`,
  /// `00255712345678`. Returns `null` for any non-Tanzanian / invalid number.
  String? _normalizeSelcomPhone(String input) {
    var digits = input.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) digits = digits.substring(1);
    if (digits.startsWith('00')) digits = digits.substring(2);

    String local;
    if (digits.startsWith('255') && digits.length == 12) {
      local = digits.substring(3);
    } else if (digits.startsWith('0') && digits.length == 10) {
      local = digits.substring(1);
    } else if (digits.length == 9) {
      local = digits;
    } else {
      return null;
    }

    // Tanzanian mobile numbers start with 6 or 7 (Vodacom, Airtel, Tigo/Mixx,
    // Halotel, TTCL, Zantel).
    if (!RegExp(r'^[67]\d{8}$').hasMatch(local)) return null;
    return '0$local';
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _initiateSelcomPurchase() async {
    if (_isSubmitting) return;

    final rawPhone = _phoneController.text.trim();
    final normalized =
        rawPhone.isEmpty ? null : _normalizeSelcomPhone(rawPhone);

    if (rawPhone.isNotEmpty && normalized == null) {
      setState(() {
        _errorText =
            'Selcom only supports Tanzanian mobile numbers (e.g. 0712345678 '
            'or 255712345678). "$rawPhone" is not a valid TZ number.';
      });
      return;
    }
    final phone = normalized ?? '';
    // Required for BOTH channels: if omitted, the backend falls back to the
    // account's profile phone (e.g. a non-TZ +880… number) as Selcom
    // `buyer_phone`, which Selcom rejects with "User not found (401)".
    if (phone.isEmpty) {
      setState(() {
        _errorText =
            'Enter a Tanzanian mobile number (e.g. 0767856324). Selcom needs '
            'a TZ number to identify the payer.';
      });
      return;
    }
    if (phone.isNotEmpty && phone != rawPhone) {
      _phoneController.text = phone;
    }

    final token = await SharedPreferenceHelper().getAccessToken();
    if (token == null || token.isEmpty) {
      EasyLoading.showError('Not logged in. Please log in first.');
      return;
    }

    _pollTimer?.cancel();
    setState(() {
      _isSubmitting = true;
      _errorText = null;
      _orderId = null;
      _paymentUrl = null;
      _pushStatus = null;
      _orderStatus = '';
      _pollAttempts = 0;
    });

    try {
      final payload = <String, dynamic>{
        'planId': widget.plan.id,
        'billingInterval': widget.priceOption.billingInterval.isEmpty
            ? 'monthly'
            : widget.priceOption.billingInterval,
        'channel': _selectedChannel,
        'checkoutOrigin': 'web',
        if (phone.isNotEmpty) 'phoneNumber': phone,
      };

      debugPrint('[Selcom] POST ${Urls.subscribeToPackage} -> $payload');

      final response = await http.post(
        Uri.parse(Urls.subscribeToPackage),
        headers: {
          'accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(payload),
      );

      debugPrint(
        '[Selcom] Status ${response.statusCode}: ${response.body}',
      );

      final decoded = response.body.isNotEmpty
          ? jsonDecode(response.body)
          : const <String, dynamic>{};
      final map = decoded is Map<String, dynamic>
          ? (decoded['data'] is Map<String, dynamic>
                ? decoded['data'] as Map<String, dynamic>
                : decoded)
          : const <String, dynamic>{};

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final orderId =
            (map['orderId'] ?? map['order_id'] ?? map['reference'] ?? '')
                .toString()
                .trim();
        final paymentUrl = (map['payment_url'] ?? map['paymentUrl'] ?? '')
            .toString()
            .trim();
        final pushStatus =
            (map['pushStatus'] ?? map['push_status'] ?? map['message'] ?? '')
                .toString()
                .trim();

        if (!mounted) return;
        setState(() {
          _orderId = orderId.isNotEmpty ? orderId : null;
          _paymentUrl = paymentUrl.isNotEmpty ? paymentUrl : null;
          _pushStatus = pushStatus.isNotEmpty ? pushStatus : null;
          _orderStatus = 'pending';
        });

        if (orderId.isNotEmpty) {
          _startPollingOrderStatus(orderId);
        }

        if (_selectedChannel == 'web' && paymentUrl.isNotEmpty && mounted) {
          await _openCheckoutWebView(paymentUrl);
        }
      } else {
        final rawMsg = map['message'] ?? decoded;
        final errMsg = rawMsg is List
            ? rawMsg.map((e) => e.toString()).join('\n')
            : rawMsg.toString();
        if (!mounted) return;
        setState(() {
          _errorText = 'HTTP ${response.statusCode}: $errMsg';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _startPollingOrderStatus(String orderId) {
    _pollTimer?.cancel();
    setState(() {
      _isPolling = true;
      _pollAttempts = 0;
    });

    // Poll every 3 seconds per Section 5 of STUDENT_APP_PAYMENT_INTEGRATION_GUIDE.md
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      await _checkOrderStatusOnce(orderId);
    });
  }

  Future<void> _checkOrderStatusOnce(String orderId) async {
    final token = await SharedPreferenceHelper().getAccessToken();
    if (token == null || token.isEmpty) return;

    try {
      final url = Urls.subscriptionPaymentStatus(orderId);
      final response = await http.get(
        Uri.parse(url),
        headers: {'accept': 'application/json', 'Authorization': 'Bearer $token'},
      );

      debugPrint(
        '[Selcom Poll] GET $url -> ${response.statusCode}: ${response.body}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        final map = decoded is Map<String, dynamic>
            ? (decoded['data'] is Map<String, dynamic>
                  ? decoded['data'] as Map<String, dynamic>
                  : decoded)
            : const <String, dynamic>{};

        final rawStatus =
            (map['status'] ??
                    map['paymentStatus'] ??
                    map['payment_status'] ??
                    'pending')
                .toString()
                .toLowerCase()
                .trim();

        if (!mounted) return;
        setState(() {
          _pollAttempts++;
          _orderStatus = rawStatus;
        });

        final isCompleted =
            const {
              'completed',
              'paid',
              'success',
              'succeeded',
              'active',
            }.contains(rawStatus) ||
            map['isPaid'] == true ||
            map['isPremium'] == true;

        final isFailed = const {
          'failed',
          'cancelled',
          'canceled',
          'expired',
          'rejected',
        }.contains(rawStatus);

        // Stop auto-polling after ~5 minutes (100 x 3s); user can still tap "Check Now".
        if (!isCompleted && !isFailed && _pollAttempts >= 100) {
          _pollTimer?.cancel();
          setState(() {
            _isPolling = false;
            _errorText =
                'Still waiting for payment confirmation. Tap "Check Now" once you have paid.';
          });
          return;
        }

        if (isCompleted) {
          _pollTimer?.cancel();
          setState(() {
            _isPolling = false;
          });
          await SubscriptionPlanService.instance.fetchCurrentSubscription();
          await widget.controller.fetchMySubscription();
          if (mounted) {
            Navigator.of(context).pop();
          }
          EasyLoading.showSuccess('Payment successful! Premium activated.');
        } else if (isFailed) {
          _pollTimer?.cancel();
          setState(() {
            _isPolling = false;
            _errorText = 'Payment status: ${rawStatus.toUpperCase()}';
          });
        }
      }
    } catch (e) {
      debugPrint('[Selcom Poll] error: $e');
    }
  }

  Future<void> _openCheckoutWebView(String checkoutUrl) async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _SelcomWebViewPage(
          url: checkoutUrl,
          orderId: _orderId,
        ),
      ),
    );
    if (_orderId != null && _orderId!.isNotEmpty && mounted) {
      await _checkOrderStatusOnce(_orderId!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    // Keep the CTA above the Android gesture/nav bar (edge-to-edge) and keyboard.
    final systemBottom = bottomInset > 0 ? 0.0 : media.viewPadding.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + systemBottom),
        constraints: BoxConstraints(maxHeight: media.size.height * 0.9),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          bottom: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 12,
                            color: Colors.green.shade800,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'SECURED BY SELCOM',
                            style: getTextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.green.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Pay with Card or Mobile Money',
                  style: getTextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.plan.title} • ${widget.priceOption.formattedCharge}',
                  style: getTextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Payment Method',
                  style: getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _channelOption(
                        value: 'web',
                        icon: Icons.language_rounded,
                        title: 'Card / Mobile Money',
                        subtitle: 'Secure Selcom page',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _channelOption(
                        value: 'wallet_push',
                        icon: Icons.phone_android_rounded,
                        title: 'Phone PIN Prompt',
                        subtitle: 'M-Pesa / Mixx / Airtel',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: _selectedChannel == 'wallet_push'
                        ? 'Mobile Money Phone Number (Required)'
                        : 'Tanzanian Phone Number (Required)',
                    hintText: '0712345678 or 255712345678',
                    prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                if (_errorText != null && _errorText!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Text(
                      _errorText!,
                      style: getTextStyle(
                        fontSize: 12.5,
                        color: Colors.red.shade800,
                      ),
                    ),
                  ),
                ],
                if (_orderId != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (_isPolling)
                              const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: Text(
                                'Order: $_orderId',
                                style: getTextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _orderStatus.toUpperCase(),
                                style: getTextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_pushStatus != null && _pushStatus!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Push: $_pushStatus',
                            style: getTextStyle(
                              fontSize: 12,
                              color: Colors.blueGrey.shade800,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          _selectedChannel == 'wallet_push'
                              ? 'Check your phone and enter your Mobile Money PIN to approve. Waiting for confirmation...'
                              : 'Waiting for payment confirmation...',
                          style: getTextStyle(
                            fontSize: 11.5,
                            color: Colors.blueGrey.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _checkOrderStatusOnce(_orderId!),
                              icon: const Icon(Icons.sync, size: 16),
                              label: const Text('Check Now'),
                            ),
                            if (_paymentUrl != null && _paymentUrl!.isNotEmpty)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _openCheckoutWebView(_paymentUrl!),
                                icon: const Icon(Icons.open_in_new, size: 16),
                                label: const Text('Reopen Checkout'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSubmitting ? null : _initiateSelcomPurchase,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.payment_rounded, size: 20),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _isSubmitting
                            ? 'Creating Order...'
                            : (_selectedChannel == 'wallet_push'
                                  ? 'Send Payment Prompt'
                                  : 'Continue to Secure Checkout'),
                        maxLines: 1,
                        style: getTextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange.shade600,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.deepOrange.shade300,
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
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _channelOption({
    required String value,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _selectedChannel == value;
    return InkWell(
      onTap: () => setState(() => _selectedChannel = value),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? Colors.deepOrange.shade50 : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? Colors.deepOrange.shade400
                : Colors.grey.shade300,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 20,
              color: selected
                  ? Colors.deepOrange.shade700
                  : Colors.grey.shade700,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: getTextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: getTextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelcomWebViewPage extends StatefulWidget {
  final String url;
  final String? orderId;

  const _SelcomWebViewPage({required this.url, this.orderId});

  @override
  State<_SelcomWebViewPage> createState() =>
      _SelcomWebViewPageState();
}

class _SelcomWebViewPageState extends State<_SelcomWebViewPage> {
  late final WebViewController _webController;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _webController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
          onWebResourceError: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.orderId != null
              ? 'Selcom Checkout'
              : 'Selcom Checkout',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Open in external browser',
            icon: const Icon(Icons.open_in_browser),
            onPressed: () async {
              final uri = Uri.tryParse(widget.url);
              if (uri != null && await canLaunchUrl(uri)) {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              }
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _webController),
          if (_isLoading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
