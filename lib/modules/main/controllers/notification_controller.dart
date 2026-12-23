import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show WidgetsBinding, WidgetsBindingObserver, AppLifecycleState;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';

import '../../../controllers/api_controller.dart';
import '../views/notifications_screen.dart';

class NotificationController extends GetxController
    with WidgetsBindingObserver {
  final RxList<Notification> notifications = <Notification>[].obs;
  final unreadOnly = false.obs;
  final isLoading = false.obs;
  final loadFailed = false.obs;
  final ApiController apiController = Get.find<ApiController>();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    checkPermission();
    fetchNotifications();
  }

  final hasMore = false.obs;
  final pushBlocked = false.obs;
  final readFailed = false.obs;
  int _page = 0, _revision = 0;
  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _revision++;
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      checkPermission();
      refreshNotifications();
    }
  }

  Future<void> checkPermission() async {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      final wasBlocked = pushBlocked.value;
      pushBlocked.value =
          settings.authorizationStatus == AuthorizationStatus.denied ||
          settings.authorizationStatus == AuthorizationStatus.notDetermined;
      if (!pushBlocked.value && wasBlocked && !isClosed) {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty && !isClosed) {
          apiController.funcController.fcmToken.value = token;
          await apiController.funcController.checkAndHandleDevice();
        }
      }
    } catch (_) {}
  }

  Future<void> loadMore() => fetchNotifications(more: true);
  Future<void> fetchNotifications({bool more = false}) async {
    if (more && (!hasMore.value || isLoading.value)) return;
    final revision = ++_revision;
    isLoading.value = true;
    loadFailed.value = false;
    try {
      final response = await apiController.fetchNotifications(
        page: more ? _page + 1 : 1,
      );
      if (revision != _revision) return;
      if (response == null) {
        loadFailed.value = true;
        return;
      }
      final results = {
        if (more)
          for (final n in notifications) n.id: n,
      };
      for (final n in response.data) {
        final data = n.data;
        final post = data is Map ? data['post_id'] ?? data['postId'] : null;
        results[n.id] = Notification(
          id: n.id,
          title: n.title,
          description: n.body,
          time: _formatDateTime(n.createdAt),
          createdAt: DateTime.tryParse(n.createdAt)?.toLocal(),
          isRead: n.isRead || results[n.id]?.isRead == true,
          postId: int.tryParse(post?.toString() ?? ''),
        );
      }
      _page = response.meta.page;
      hasMore.value = _page < response.meta.totalPages;
      notifications.assignAll(results.values);
    } catch (_) {
      if (revision == _revision) loadFailed.value = true;
    } finally {
      if (revision == _revision) isLoading.value = false;
    }
  }

  String _formatDateTime(String dateTimeString) {
    try {
      final dateTime = DateTime.parse(dateTimeString);
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inMinutes < 1) {
        return 'hozir'.tr;
      } else if (difference.inMinutes < 60) {
        return '${difference.inMinutes} ${'daqiqa oldin'.tr}';
      } else if (difference.inHours < 24) {
        return '${difference.inHours} ${'soat oldin'.tr}';
      } else if (difference.inDays < 7) {
        return '${difference.inDays} ${'kun oldin'.tr}';
      } else {
        return '${dateTime.day}-${dateTime.month}-${dateTime.year}';
      }
    } catch (e) {
      return dateTimeString;
    }
  }

  Future<void> markAsRead(int index) async {
    if (index >= 0 && index < notifications.length) {
      final notification = notifications[index];
      if (!notification.isRead) {
        final success = await apiController.markNotificationAsRead(
          notification.id,
        );
        readFailed.value = !success;
        if (success) {
          final current = notifications.indexWhere(
            (n) => n.id == notification.id,
          );
          if (current >= 0)
            notifications[current] = notification.copyWith(isRead: true);
          debugPrint('Notification ${notification.id} marked as read');
        } else {
          debugPrint('Failed to mark notification ${notification.id} as read');
        }
      }
    }
  }

  Future<void> refreshNotifications() async {
    await fetchNotifications();
  }

  Future<void> markAllAsRead() async {
    final success = await apiController.markAllNotificationsAsRead();
    readFailed.value = !success;
    if (success) {
      // Update all notifications locally to read
      for (int i = 0; i < notifications.length; i++) {
        notifications[i] = notifications[i].copyWith(isRead: true);
      }
      debugPrint('All notifications marked as read');
    } else {
      debugPrint('Failed to mark all notifications as read');
    }
  }
}

// Extension Notification uchun copyWith (o'zgartirish uchun)
extension NotificationExtension on Notification {
  Notification copyWith({
    int? id,
    String? title,
    String? description,
    String? time,
    bool? isRead,
  }) {
    return Notification(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      time: time ?? this.time,
      createdAt: createdAt,
      postId: postId,
      isRead: isRead ?? this.isRead,
    );
  }
}
