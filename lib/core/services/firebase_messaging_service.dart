import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/services/notification_navigation_helper.dart';
import 'package:msollaally/core/services/subscription_plan_service.dart';
import 'package:msollaally/core/services/user_role_service.dart';
import 'package:msollaally/core/services/websocket/social_socket_service.dart';
import 'package:msollaally/firebase_options.dart';
import 'package:msollaally/routes/app_route.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('Background message received: ${message.messageId}');
}

class FirebaseMessagingService {
  FirebaseMessagingService._();

  static const String _androidChannelId = 'high_importance_channel';
  static const String _androidChannelName = 'High Importance Notifications';

  static String? _cachedToken;
  static bool _localNotificationsReady = false;

  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _setupLocalNotifications();
    await _requestPermissions();

    final messaging = FirebaseMessaging.instance;
    _cachedToken = await messaging.getToken();

    debugPrint('FCM token: $_cachedToken');

    FirebaseMessaging.onMessage.listen(_showForegroundNotification);
    FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

    messaging.onTokenRefresh.listen((token) {
      _cachedToken = token;
      debugPrint('FCM token refreshed: $token');
    });

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleNotificationTap(initialMessage);
    }
  }

  static Future<String?> getFcmToken() async {
    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      return _cachedToken;
    }

    try {
      _cachedToken = await FirebaseMessaging.instance.getToken();
      return _cachedToken;
    } catch (error) {
      debugPrint('Failed to get FCM token: $error');
      return null;
    }
  }

  static Future<void> _requestPermissions() async {
    final messaging = FirebaseMessaging.instance;

    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    debugPrint('FCM permission: ${settings.authorizationStatus}');

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    final androidPlugin = _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.requestNotificationsPermission();
  }

  static Future<void> _setupLocalNotifications() async {
    if (_localNotificationsReady) {
      return;
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();

    await _localNotificationsPlugin.initialize(
      const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final rawPayload = response.payload;
        if (rawPayload != null && rawPayload.trim().startsWith('{')) {
          try {
            final decoded = Map<String, dynamic>.from(
              jsonDecode(rawPayload) as Map,
            );
            _routeNotificationPayload(decoded);
            return;
          } catch (_) {}
        }
        _navigateToNotificationScreen();
      },
    );

    const channel = AndroidNotificationChannel(
      _androidChannelId,
      _androidChannelName,
      description: 'Used for push notifications.',
      importance: Importance.high,
    );

    await _localNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    _localNotificationsReady = true;
  }

  static String? _extractEventType(RemoteMessage message) {
    final data = message.data;
    return (data['type'] ??
            data['notificationType'] ??
            data['notification_type'] ??
            data['event'])
        ?.toString();
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    debugPrint('Foreground message received: ${message.messageId}');

    final eventType = _extractEventType(message);
    if (SubscriptionPlanService.isSubscriptionLifecycleEvent(eventType)) {
      await SubscriptionPlanService.instance.fetchCurrentSubscription();
    }

    // Forward realtime Fursa Q&A push payloads to SocialSocketService stream so active Q&A views refresh immediately
    if (_isFursaQnaMessage(message) &&
        Get.isRegistered<SocialSocketService>()) {
      Get.find<SocialSocketService>().onNotification.add(
        Map<String, dynamic>.from(message.data),
      );
    }

    final notification = message.notification;
    if (notification == null) {
      return;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return;
    }

    await _localNotificationsPlugin.show(
      notification.hashCode,
      notification.title,
      notification.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannelId,
          _androidChannelName,
          channelDescription: 'Used for push notifications.',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: jsonEncode(message.data),
    );
  }

  static Future<void> showLocalSecurityNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _setupLocalNotifications();
      await _localNotificationsPlugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannelId,
            _androidChannelName,
            channelDescription: 'Used for security and push notifications.',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (e) {
      debugPrint('showLocalSecurityNotification error: $e');
    }
  }

  static bool _isFursaQnaMessage(RemoteMessage message) {
    final data = message.data;
    final entityType =
        (data['entityType'] ?? data['entity_type'] ?? data['type'] ?? '')
            .toString()
            .toLowerCase();
    if (entityType == 'fursa_qna') return true;
    final rawMeta = data['metadata'];
    if (rawMeta is String && rawMeta.contains('fursa_qna')) return true;
    return false;
  }

  static bool _isGigPostedPayload(Map<String, dynamic> data) {
    final type =
        (data['type'] ??
                data['notificationType'] ??
                data['notification_type'] ??
                data['entityType'] ??
                data['entity_type'] ??
                '')
            .toString()
            .toLowerCase()
            .trim();
    if (type == 'gig_posted' || type == 'gig') return true;
    final rawData = data['data'] ?? data['metadata'];
    if (rawData is String && rawData.toLowerCase().contains('gig')) {
      return true;
    }
    return data.containsKey('gigId') || data.containsKey('gig_id');
  }

  static void _handleNotificationTap(RemoteMessage message) {
    debugPrint('Notification opened: ${message.messageId}');
    _routeNotificationPayload(Map<String, dynamic>.from(message.data));
  }

  static void _routeNotificationPayload(Map<String, dynamic> data) {
    final eventType =
        (data['type'] ??
                data['notificationType'] ??
                data['notification_type'] ??
                data['event'])
            ?.toString();
    if (SubscriptionPlanService.isSubscriptionLifecycleEvent(eventType)) {
      SubscriptionPlanService.instance.fetchCurrentSubscription();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 400), () {
          Get.toNamed(AppRoute.studentupgrade);
        });
      });
      return;
    }

    Map<String, dynamic> nested = {};
    final rawNested = data['data'] ?? data['metadata'];
    if (rawNested is Map) {
      nested = Map<String, dynamic>.from(rawNested);
    } else if (rawNested is String && rawNested.trim().startsWith('{')) {
      try {
        nested = Map<String, dynamic>.from(jsonDecode(rawNested) as Map);
      } catch (_) {}
    }

    final entityType =
        (data['entityType'] ??
                data['entity_type'] ??
                data['type'] ??
                nested['type'] ??
                nested['entityType'] ??
                '')
            .toString()
            .toLowerCase();

    if (entityType == 'fursa_qna' ||
        (rawNested is String && rawNested.contains('fursa_qna'))) {
      final compId = nested['competitionId'] ?? data['competitionId'];
      final threadId =
          (nested['threadId'] ?? data['threadId'])?.toString();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 400), () {
          NotificationNavigationHelper.navigateToFursaQna(
            competitionId: compId,
            threadId: threadId,
          );
        });
      });
      return;
    }

    if (_isGigPostedPayload(data)) {
      final gigId =
          data['gigId'] ??
          data['gig_id'] ??
          nested['gigId'] ??
          nested['gig_id'] ??
          data['entityId'] ??
          nested['id'];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 400), () {
          NotificationNavigationHelper.navigateToGigDetails(gigId);
        });
      });
      return;
    }

    _navigateToNotificationScreen();
  }

  static void _navigateToNotificationScreen() {
    final String route;
    if (UserRoleService.isTeacher) {
      route = AppRoute.teacherNotificationScreen;
    } else if (UserRoleService.isRecruiter) {
      route = AppRoute.recruiterNotificationScreen;
    } else if (UserRoleService.isStudent) {
      route = AppRoute.studentNotificationPage;
    } else {
      route = AppRoute.studentNotificationPage;
    }

    debugPrint('Navigating to notification screen: $route');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 500), () {
        Get.toNamed(route);
      });
    });
  }
}
