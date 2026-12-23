import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../config/routes/app_routes.dart';
import '../firebase_options.dart';
import '../modules/main/controllers/notification_controller.dart';
import '../modules/main/views/post_detail_screen.dart';
import 'api_controller.dart';
import 'funcController.dart';
import 'notification_routing.dart';

class InitNotification {
  static bool _isInitialized = false;
  static RemoteMessage? _initialMessage;
  static final _presented = MessageDeduplicator();
  static final _opened = MessageDeduplicator();

  static Future<void> initialize() async {
    if (kIsWeb || _isInitialized) return;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      FirebaseMessaging.onBackgroundMessage(_backgroundHandler);
      final messaging = FirebaseMessaging.instance;
      FirebaseMessaging.onMessage.listen((message) {
        if (!_presented.accept(message.messageId)) return;
        _refreshInbox();
        // iOS foreground bildirishnomasini tizimning o'zi ko'rsatadi.
        // Snackbar ham chiqarish bitta xabarni ikki marta ko'rsatadi.
        if (defaultTargetPlatform == TargetPlatform.iOS &&
            message.notification != null) {
          return;
        }
        final title = message.notification?.title ?? 'Yangi bildirishnoma';
        final body = message.notification?.body ?? 'Ko‘rish uchun bosing';
        Get.snackbar(
          title,
          body,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 5),
          onTap: (_) => _openMessage(message),
        );
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_openMessage);
      messaging.onTokenRefresh.listen((token) {
        final func = Get.find<FuncController>();
        if (token.isEmpty || token == func.fcmToken.value) return;
        func.fcmToken.value = token;
        func.checkAndHandleDevice();
      }, onError: (Object _) => debugPrint('FCM token yangilanmadi.'));
      _isInitialized = true;
      // Android 13+ ruxsati yoki token xatosi xabar oqimini to'xtatmasin.
      try {
        await messaging.requestPermission();
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      } catch (error) {
        debugPrint('Bildirishnoma ruxsati olinmadi: $error');
      }
      try {
        final token = await messaging.getToken();
        Get.find<FuncController>().fcmToken.value = token ?? '';
      } catch (error) {
        debugPrint('FCM token olinmadi: $error');
      }
      try {
        _initialMessage = await messaging.getInitialMessage();
      } catch (error) {
        debugPrint('Dastlabki bildirishnoma olinmadi: $error');
      }
    } catch (error) {
      debugPrint('Bildirishnomalarni sozlab bo‘lmadi: $error');
    }
  }

  static Future<void> openInitialMessage() async {
    final message = _initialMessage;
    _initialMessage = null;
    if (message == null) return;
    // Splash sahifasi asosiy oynaga o'tib bo'lgach navigatsiya qilish.
    for (var attempt = 0; attempt < 60; attempt++) {
      if (Get.currentRoute == AppRoutes.main) {
        await _openMessage(message);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  static void _refreshInbox() {
    if (Get.isRegistered<NotificationController>()) {
      Get.find<NotificationController>().refreshNotifications();
    }
  }

  static Future<void> _openMessage(RemoteMessage message) async {
    if (!_opened.accept(message.messageId)) return;
    _refreshInbox();
    final target = NotificationTarget.fromData(message.data);
    try {
      if (target.destination == NotificationDestination.chat) {
        final room = await Get.find<ApiController>().fetchChatRoom(target.id!);
        Get.toNamed(AppRoutes.messagesDetail, arguments: room);
        return;
      }
      if (target.destination == NotificationDestination.post) {
        final post = await Get.find<ApiController>().fetchPostDetail(
          target.id!,
        );
        if (post != null) {
          Get.to(() => PostDetailScreen(post: post));
          return;
        }
      }
    } catch (error) {
      debugPrint('Bildirishnoma manzili ochilmadi: $error');
    }
    Get.toNamed(AppRoutes.notifications);
  }

  @pragma('vm:entry-point')
  static Future<void> _backgroundHandler(RemoteMessage message) async {
    // Notification payloadini fonda Android/iOS ko'rsatadi. Bu yerda ikkinchi
    // lokal bildirishnoma yaratish xabarni takror ko'rsatishi mumkin.
    debugPrint('Fondagi bildirishnoma: ${message.messageId}');
  }
}
