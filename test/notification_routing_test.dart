import 'package:flutter_test/flutter_test.dart';
import 'package:ishtopchi/controllers/notification_routing.dart';

void main() {
  test('same message ID is shown once', () {
    final deduplicator = MessageDeduplicator();
    expect(deduplicator.accept('message-1'), isTrue);
    expect(deduplicator.accept('message-1'), isFalse);
    expect(deduplicator.accept('message-2'), isTrue);
  });

  test('chat, post and unknown messages resolve safely', () {
    expect(
      NotificationTarget.fromData({'chat_room_id': '12'}).destination,
      NotificationDestination.chat,
    );
    expect(NotificationTarget.fromData({'post_id': 8}).id, 8);
    expect(
      NotificationTarget.fromData({'order_id': 4}).destination,
      NotificationDestination.inbox,
    );
  });
}
