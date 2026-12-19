enum NotificationDestination { chat, post, inbox }

class NotificationTarget {
  const NotificationTarget(this.destination, this.id);

  final NotificationDestination destination;
  final int? id;

  factory NotificationTarget.fromData(Map<String, dynamic> data) {
    int? readId(String key) => int.tryParse('${data[key] ?? ''}');
    final roomId = readId('chat_room_id') ?? readId('room_id');
    if (roomId != null && roomId > 0) {
      return NotificationTarget(NotificationDestination.chat, roomId);
    }
    final postId = readId('post_id');
    if (postId != null && postId > 0) {
      return NotificationTarget(NotificationDestination.post, postId);
    }
    return const NotificationTarget(NotificationDestination.inbox, null);
  }
}

class MessageDeduplicator {
  final Set<String> _seen = <String>{};

  bool accept(String? messageId) {
    if (messageId == null || messageId.isEmpty) return true;
    if (!_seen.add(messageId)) return false;
    if (_seen.length > 100) _seen.remove(_seen.first);
    return true;
  }
}
