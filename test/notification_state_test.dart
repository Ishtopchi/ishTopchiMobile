import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/modules/main/controllers/notification_controller.dart';
import 'package:ishtopchi/modules/main/views/notifications_screen.dart';

void main() {
  test('o‘qilgan deb belgilash e’lon havolasi va sanani saqlaydi', () {
    final createdAt = DateTime(2026, 12, 15);
    final notification = Notification(
      id: 7,
      title: 'E’lon tasdiqlandi',
      description: 'E’lon joylandi',
      time: 'hozir',
      createdAt: createdAt,
      postId: 21,
    );
    final updated = notification.copyWith(isRead: true);
    expect(updated.isRead, isTrue);
    expect(updated.postId, 21);
    expect(updated.createdAt, createdAt);
  });
}
