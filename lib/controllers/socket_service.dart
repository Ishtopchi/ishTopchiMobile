import 'package:socket_io_client/socket_io_client.dart' as io;

typedef Json = Map<String, dynamic>;

class SocketService {
  static final SocketService _i = SocketService._internal();
  factory SocketService() => _i;
  SocketService._internal();

  io.Socket? _socket;
  final _rooms = <int>{};

  bool get isConnected => _socket?.connected == true;

  // Listeners
  final _onNewMessage = <void Function(Json)>[];
  final _onMessageStatus = <void Function(Json)>[];
  final _onUserOnline = <void Function(Json)>[];
  final _onUserOffline = <void Function(Json)>[];
  final _onUserPresence = <void Function(Json)>[];
  final _onError = <void Function(String)>[];

  void connect({required String token}) {
    if (_socket != null) return;

    _socket = io.io(
      'wss://ishtopchi.uz',
      io.OptionBuilder()
          .setPath('/api/socket.io') // <-- /socket.io
          .enableForceNew()
          .setTransports(['websocket']) // mobil uchun barqaror
          .enableReconnection()
          .setReconnectionAttempts(9999)
          .setReconnectionDelay(1000)
          .setAuth({'token': token}) // NestJS: client.handshake.auth.token
          .build(),
    );

    // Optional: socket.io internal options
    _socket!.io.options?['timeout'] = 20000;

    // Lifecycle
    _socket!.on('connect', (_) {
      for (final id in _rooms) {
        _socket!.emit('joinChat', id);
      }
      updatePresence(true);
    });
    _socket!.on('disconnect', (_) {
      for (final cb in _onUserPresence) {
        cb({'disconnected': true});
      }
    });
    _socket!.on('connect_error', (e) => _notifyError('connect_error: $e'));
    _socket!.on('error', (e) => _notifyError('error: $e'));

    // === Server eventlari (NestJS Gateway) ===
    _socket!.on('newMessage', (data) {
      final json = _asJson(data);
      for (final cb in _onNewMessage) {
        cb(json);
      }
    });

    _socket!.on('messageStatus', (data) {
      final json = _asJson(data);
      for (final cb in _onMessageStatus) {
        cb(json);
      }
    });

    _socket!.on('userOnline', (data) {
      final json = _asJson(data);
      for (final cb in _onUserOnline) {
        cb(json);
      }
    });

    _socket!.on('userOffline', (data) {
      final json = _asJson(data);
      for (final cb in _onUserOffline) {
        cb(json);
      }
    });

    _socket!.on('userPresence', (data) {
      final json = _asJson(data);
      for (final cb in _onUserPresence) {
        cb(json);
      }
    });
  }

  // Rooms
  void joinChat(int chatRoomId) {
    _rooms.add(chatRoomId);
    if (!isConnected) return _notifyError('Socket ulanmagan');
    _socket!.emit('joinChat', chatRoomId);
    _log('emit joinChat: $chatRoomId');
  }

  void leaveChat(int chatRoomId) {
    _rooms.remove(chatRoomId);
    if (!isConnected) return _notifyError('Socket ulanmagan');
    _socket!.emit('leaveChat', chatRoomId);
    _log('emit leaveChat: $chatRoomId');
  }

  // Messaging
  Future<bool> sendMessage({
    required int chatRoomId,
    required String content,
  }) async {
    if (!isConnected) {
      _notifyError('Socket ulanmagan');
      return false;
    }
    final payload = {'chatRoomId': chatRoomId, 'content': content};
    try {
      final result = await _socket!
          .timeout(10000)
          .emitWithAckAsync('sendMessage', payload);
      if (result is Map && result['id'] is int) {
        for (final cb in _onNewMessage.toList()) {
          cb(_asJson(result));
        }
        return true;
      }
      return false;
    } catch (_) {
      _notifyError('Xabar yuborilmadi. Qayta urinib ko‘ring.');
      return false;
    }
  }

  // Presence (Serverdagi event nomi hozir "udatePresence")
  void updatePresence(bool isOnline) {
    if (!isConnected) return _notifyError('Socket ulanmagan');
    _socket!.emit('udatePresence', {'isOnline': isOnline});
    _log('emit udatePresence: {isOnline: $isOnline}');
  }

  // Listeners qo‘shish
  void onNewMessage(void Function(Json) cb) => _onNewMessage.add(cb);
  void onMessageStatus(void Function(Json) cb) => _onMessageStatus.add(cb);
  void onUserOnline(void Function(Json) cb) => _onUserOnline.add(cb);
  void onUserOffline(void Function(Json) cb) => _onUserOffline.add(cb);
  void onUserPresence(void Function(Json) cb) => _onUserPresence.add(cb);
  void onError(void Function(String) cb) => _onError.add(cb);

  // Listeners o‘chirish
  void removeNewMessageListener(void Function(Json) cb) =>
      _onNewMessage.remove(cb);
  void removeMessageStatusListener(void Function(Json) cb) =>
      _onMessageStatus.remove(cb);
  void removeUserOnlineListener(void Function(Json) cb) =>
      _onUserOnline.remove(cb);
  void removeUserOfflineListener(void Function(Json) cb) =>
      _onUserOffline.remove(cb);
  void removeUserPresenceListener(void Function(Json) cb) =>
      _onUserPresence.remove(cb);
  void removeErrorListener(void Function(String) cb) => _onError.remove(cb);

  void disconnect() {
    try {
      _socket?.dispose();
      _socket?.disconnect();
    } finally {
      _rooms.clear();
      _socket = null;
      _log('socket closed');
    }
  }

  // Helpers
  Json _asJson(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'data': data};
  }

  void _notifyError(String msg) {
    for (final cb in _onError) {
      cb(msg);
    }
  }

  void _log(String msg) {
    // ignore: avoid_print
    print('[SocketService] $msg');
  }
}
