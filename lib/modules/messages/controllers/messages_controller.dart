import 'package:get/get.dart';
import '../../../core/models/chat_rooms.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../controllers/socket_service.dart';

class MessagesController extends GetxController {
  final Rx<ChatRooms?> chatRoomsModel = Rx<ChatRooms?>(null);
  final isLoading = false.obs;
  final loadFailed = false.obs;

  final ApiController apiController = Get.put(ApiController());
  final FuncController funcController = Get.put(FuncController());
  final SocketService socketService = SocketService();

  final online = <int>{}.obs;
  final services = <int, String>{}.obs;
  int _sequence = 0;
  Worker? _session;
  void _presence(Map<String, dynamic> event) {
    if (event['disconnected'] == true) {
      online.clear();
      return;
    }
    final id = event['userId'];
    if (id is! int) return;
    if (event['isOnline'] == true) {
      online.add(id);
    } else {
      online.remove(id);
    }
  }

  bool _listenersRegistered = false;

  @override
  void onInit() {
    super.onInit();
    funcController.getToken();
    _session = ever<String>(funcController.globalToken, (token) {
      _sequence++;
      _lastId = null;
      online.clear();
      services.clear();
      chatRoomsModel.value = null;
      isLoading.value = false;
      socketService.disconnect();
      if (token.isNotEmpty) {
        fetchMessages();
      }
    });

    fetchMessages();
  }

  @override
  void onClose() {
    _sequence++;
    _session?.dispose();
    socketService.removeUserOnlineListener(_presence);
    socketService.removeUserOfflineListener(_presence);
    socketService.removeUserPresenceListener(_presence);
    // Remove listeners to prevent duplicates
    if (_listenersRegistered) {
      socketService.removeNewMessageListener(_onNewMessage);
      _listenersRegistered = false;
    }
    // Update presence to offline when leaving messages screen
    socketService.updatePresence(false);
    super.onClose();
  }

  int? _lastId;
  void _onNewMessage(Map<String, dynamic> data) {
    if (data['id'] is int) {
      if (_lastId == data['id']) return;
      _lastId = data['id'];
    }
    fetchMessages();
  }

  void _setupSocketConnection() {
    final token = funcController.getToken();
    if (token != null && token.isNotEmpty) {
      // Connect to socket if not already connected
      if (!socketService.isConnected) {
        socketService.connect(token: token);
      }

      // Only register listeners once
      if (!_listenersRegistered) {
        // Listen for new messages to refresh chat rooms
        socketService.onUserOnline(_presence);
        socketService.onUserOffline(_presence);
        socketService.onUserPresence(_presence);
        socketService.onNewMessage(_onNewMessage);
        _listenersRegistered = true;
      }

      // Update presence when user opens messages screen
      socketService.updatePresence(true);
    }
  }

  Future<void> _loadServices(int revision) async {
    if (!ApiController.serviceApiEnabled) return;
    try {
      final orders = await apiController.fetchMyServiceOrders();
      if (revision != _sequence) return;
      final titles = <int, String>{};
      for (final order in orders) {
        final room = int.tryParse('${order["chat_room_id"]}');
        if (room != null) {
          titles.putIfAbsent(
            room,
            () => order['service_post']?['title']?.toString() ?? 'Xizmat',
          );
        }
      }
      services.assignAll(titles);
    } catch (_) {
      // Orders are optional. Keep the last known labels on network failure.
    }
  }

  Future<void> fetchMessages() async {
    if (funcController.globalToken.isEmpty) return;
    _setupSocketConnection();
    final revision = ++_sequence;
    isLoading.value = true;
    loadFailed.value = false;
    try {
      final result = await apiController.fetchChatRooms();
      if (revision != _sequence) return;
      final all = result.data;
      for (int page = 2; page <= all.meta.totalPages; page++) {
        final next = (await apiController.fetchChatRooms(page: page)).data;
        if (revision != _sequence) return;
        all.applicationRooms.addAll(next.applicationRooms);
        all.postOwnerRooms.addAll(next.postOwnerRooms);
        all.otherRooms.addAll(next.otherRooms);
      }
      chatRoomsModel.value = result;
      if (all.otherRooms.isNotEmpty) _loadServices(revision);
    } catch (_) {
      if (revision == _sequence) loadFailed.value = true;
    } finally {
      if (revision == _sequence) isLoading.value = false;
    }
  }
}
