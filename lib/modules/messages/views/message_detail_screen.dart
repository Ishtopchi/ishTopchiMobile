import '../../ai/voice_input.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../profile/views/account_ui.dart';
import '../../main/views/post_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:get/get.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/emoji_picker_sheet.dart';
import '../../../config/theme/app_dimensions.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/socket_service.dart';
import '../../../core/models/chat_rooms.dart';
import '../../../core/services/show_toast.dart';
import '../../../controllers/funcController.dart';
import '../../profile/views/service_provider_screen.dart';
import '../controllers/messages_controller.dart';

class MessageDetailScreen extends StatefulWidget {
  const MessageDetailScreen({super.key,this.initialRoom,this.draft=''});
  final OtherRoom? initialRoom;
  final String draft;

  @override
  State<MessageDetailScreen> createState() => _MessageDetailScreenState();
}

class _MessageDetailScreenState extends State<MessageDetailScreen> {
  final SocketService _socketService = SocketService();
  final ApiController _apiController = Get.find<ApiController>();
  final FuncController _funcController = Get.find<FuncController>();
  final List<Map<String, dynamic>> _messages = [];
  final prompt = TextEditingController();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final Set<int> _processedMessageIds = <int>{};
  late final dynamic _room;
  late final User _otherUser;
  late final int? _currentUserId;
  late final dynamic _currentUser;
  bool _isLoading = true;
  bool _initializing = true;
  bool _profileUnavailable = false;
  bool _listenersRegistered = false;
  bool _isSending = false;
  bool _suggesting = false,
      searchOpen = false,
      _olderLoading = false,
      _historyFailed = false;
  String searchTerm = '';
  int _page = 0, _pages = 1;
  Map<String, dynamic>? _serviceOrder;
  int? _editingMessageId; // Tahrirlanayotgan xabar ID si

  @override
  void initState() {
    super.initState();
    _room = widget.initialRoom ?? Get.arguments;
    _textController.text = widget.draft;
    if (_room == null) {
      _profileUnavailable = true;
      _initializing = false;
      return;
    }
    _initializeRoom();
  }

  Future<void> _initializeRoom() async {
    if (_funcController.userMe.value.data == null) {
      await _apiController.getMe();
    }
    if (!mounted) return;
    final user = _funcController.userMe.value.data;
    if (user == null) {
      setState(() {
        _profileUnavailable = true;
        _initializing = false;
      });
      return;
    }
    _currentUserId = user.id;
    _currentUser = user;
    _otherUser = _room.user1.id == user.id ? _room.user2 : _room.user1;
    setState(() => _initializing = false);
    _setupSocketConnection();
    _loadMessages();
    _loadServiceOrder();
  }

  Future<void> _loadServiceOrder() async {
    try {
      final orders = await _apiController.fetchMyServiceOrders();
      if (!mounted) return;
      final matching =
          orders
              .where(
                (order) =>
                    int.tryParse('${order['chat_room_id'] ?? ''}') == _room.id,
              )
              .toList();
      setState(() => _serviceOrder = matching.isEmpty ? null : matching.first);
    } catch (_) {
      // Oddiy suhbat xizmat API mavjud bo‘lmasa ham ishlaydi.
    }
  }

  Future<void> _changeServiceOrder(String status) async {
    final id = _serviceOrder?['id'];
    if (id is! int) return;
    try {
      await _apiController.updateServiceOrder(id, status);
      await _loadServiceOrder();
    } catch (_) {
      Get.snackbar('Xatolik', 'Buyurtma holatini yangilab bo‘lmadi.');
    }
  }

  Widget _serviceOrderBanner(BuildContext context) {
    final order = _serviceOrder!;
    final status = '${order['status'] ?? ''}';
    final provider = (order['provider'] as Map?)?['user'] as Map?;
    final isProvider = provider?['id'] == _currentUserId;
    String? action;
    String? next;
    if (isProvider && status == 'NEW') {
      action = 'Qabul qilish';
      next = 'ACCEPTED';
    } else if (isProvider && ['ACCEPTED', 'IN_PROGRESS'].contains(status)) {
      action = 'Bajarildi';
      next = 'AWAITING_CUSTOMER_CONFIRMATION';
    } else if (!isProvider && status == 'AWAITING_CUSTOMER_CONFIRMATION') {
      action = 'Yakunlanganini tasdiqlash';
      next = 'COMPLETED';
    }
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xizmat: ${order['service_post']?['title'] ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(
              status == 'AWAITING_CUSTOMER_CONFIRMATION'
                  ? 'Mijoz tasdig‘i kutilmoqda'
                  : status == 'COMPLETED'
                  ? 'Yakunlandi'
                  : status == 'ACCEPTED'
                  ? 'Qabul qilindi'
                  : status == 'NEW'
                  ? 'Yangi buyurtma'
                  : status,
            ),
            if (order['service_post']?['id'] is int)
              TextButton(
                onPressed: () => _openListing(order['service_post']['id']),
                child: Text('Xizmatni ko‘rish'.tr),
              ),
            if (action != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => _changeServiceOrder(next!),
                  child: Text(action),
                ),
              ),
            if (status == 'COMPLETED')
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Get.to(() => const ServiceProviderScreen()),
                  child: const Text('Baholash va buyurtma tafsilotlari'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _setupSocketConnection() {
    final token = _funcController.getToken();
    if (token != null && token.isNotEmpty) {
      // Connect to socket if not already connected
      if (!_socketService.isConnected) {
        _socketService.connect(token: token);
      }

      // Only register listeners once
      if (!_listenersRegistered) {
        // Listen for new messages
        _socketService.onNewMessage(_onNewMessage);

        // Listen for message status updates
        _socketService.onMessageStatus(_onMessageStatus);

        _listenersRegistered = true;
      }

      // Join the chat room
      _socketService.joinChat(_room.id);

      // Update presence to online
      _socketService.updatePresence(true);
    }
  }

  Future<void> _loadMessages() async {
    if (_olderLoading || _page >= _pages) return;
    setState(() {
      _olderLoading = true;
      _historyFailed = false;
    });
    try {
      // Fetch messages from API
      final response = await _apiController.fetchChatRoomMessages(
        _room.id,
        page: _page + 1,
      );
      if (!mounted) return;
      _pages = response.meta.totalPages;
      _page++;

      // Convert API messages to the format used by the screen
      final apiMessages =
          response.data.map((msg) {
            return {
              'id': msg.id,
              'content': msg.content,
              'senderId': msg.sender.id,
              'createdAt': msg.createdAt.toIso8601String(),
              'status': msg.isRead ? 'seen' : 'delivered',
              'mediaUrl': msg.mediaUrl,
              'resume': msg.resume,
            };
          }).toList();

      setState(() {
        for (final msg in apiMessages) {
          if (_processedMessageIds.add(msg['id'] as int)) _messages.add(msg);
        }
        _olderLoading = false;
        _isLoading = false;
      });

      // Sort messages in ascending order (oldest first) for reverse ListView
      _messages.sort(
        (a, b) => DateTime.parse(
          a['createdAt'],
        ).compareTo(DateTime.parse(b['createdAt'])),
      );
      if (_page == 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (_) {
      if (!mounted) return;
      _olderLoading = false;
      _historyFailed = true;
      setState(() {
        _isLoading = false;
      });
      ShowToast.show('Xatolik', 'Xabarlar yuklashda xatolik yuz berdi', 3, 1);
    }
  }

  @override
  void dispose() {
    if (_listenersRegistered) {
      _socketService.leaveChat(_room.id);
      _socketService.removeNewMessageListener(_onNewMessage);
      _socketService.removeMessageStatusListener(_onMessageStatus);
      _listenersRegistered = false;
    }
    prompt.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  String _getDateString(String createdAt) {
    try {
      final dateTime = DateTime.parse(createdAt).toLocal();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final messageDate = DateTime(dateTime.year, dateTime.month, dateTime.day);
      final difference = today.difference(messageDate).inDays;
      if (difference == 0) {
        return 'Bugun'.tr;
      } else if (difference == 1) {
        return 'Kecha'.tr;
      } else {
        return '${messageDate.day}/${messageDate.month}/${messageDate.year}';
      }
    } catch (e) {
      return createdAt;
    }
  }

  Widget _buildDateHeader(BuildContext context, String date) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 14),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: colors.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          date,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurface.withValues(alpha: 0.55),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  String _formatTime(String createdAt) {
    try {
      final dateTime = DateTime.parse(createdAt).toLocal();
      return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return '';
    }
  }

  void _onNewMessage(Map<String, dynamic> data) {
    if (!mounted || _initializing) return;
    final roomId =
        data['chatRoomId'] ?? data['chat_room_id'] ?? data['chatRoom']?['id'];
    if (roomId?.toString() != _room.id.toString()) return;
    // Extract message ID
    final messageId = data['id'] ?? data['messageId'];

    // Check if message ID is valid and is an integer
    if (messageId == null || messageId is! int) {
      return;
    }

    // Check if message was already processed to prevent duplicates
    if (_processedMessageIds.contains(messageId)) {
      return; // Skip duplicate messages
    }

    // Mark message as processed
    _processedMessageIds.add(messageId);

    // Convert socket message data to the format used by the screen
    final message = {
      'id': messageId,
      'content': data['content'] ?? '',
      'senderId': data['senderId'] ?? data['sender']?['id'],
      'createdAt':
          data['createdAt'] ??
          data['created_at'] ??
          DateTime.now().toIso8601String(),
      'status': data['status'] ?? 'sent',
      'mediaUrl': data['mediaUrl'] ?? data['media_url'],
      'resume': data['resume'],
    };

    setState(() {
      _messages.add(message);
      // Sort messages in ascending order (oldest first) for reverse ListView
      _messages.sort(
        (a, b) => DateTime.parse(
          a['createdAt'],
        ).compareTo(DateTime.parse(b['createdAt'])),
      );
      _scrollToBottom();
    });
  }

  void _onMessageStatus(Map<String, dynamic> data) {
    setState(() {
      final messageId = data['messageId'];
      final status = data['status'];
      final index = _messages.indexWhere((msg) => msg['id'] == messageId);
      if (index != -1) {
        _messages[index]['status'] = status;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_initializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_room == null) {
      return Scaffold(
        appBar: AppBar(title: Text('Chatlar'.tr)),
        body: Center(child: Text('Suhbat topilmadi'.tr)),
      );
    }
    if (_profileUnavailable) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: Center(
          child: TextButton(
            onPressed: () {
              setState(() {
                _initializing = true;
                _profileUnavailable = false;
              });
              _initializeRoom();
            },
            child: const Text('Qayta urinish'),
          ),
        ),
      );
    }
    return _buildChatScreen(context);
  }

  /// Suhbatdosh nomi va harfli avatar. Panel uslubi mavzudan keladi.
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    final name =
        [
          _otherUser.firstName,
          _otherUser.lastName,
        ].whereType<String>().join(' ').trim();
    final picture = _otherUser.profilePicture;
    final image =
        picture == null || picture.isEmpty
            ? null
            : Uri.parse(
              const String.fromEnvironment(
                'ISHTOPCHI_API_BASE_URL',
                defaultValue: 'https://ishtopchi.uz/api',
              ),
            ).resolve(picture).toString();
    return AppBar(
      backgroundColor: accountNavy,
      foregroundColor: Colors.white,
      actionsIconTheme: const IconThemeData(color: Colors.white),
      iconTheme: const IconThemeData(color: Colors.white),
      titleSpacing: 0,
      actions: [
        IconButton(
          tooltip: 'Xabarlardan qidirish'.tr,
          onPressed:
              () => setState(() {
                searchOpen = !searchOpen;
                searchTerm = '';
              }),
          icon: Icon(searchOpen ? Icons.close : Icons.search),
        ),
        PopupMenuButton<bool>(
          tooltip: 'Amallar'.tr,
          icon: const Icon(LucideIcons.ellipsisVertical),
          onSelected: _confirmDeleteConversation,
          itemBuilder:
              (_) => const [
                PopupMenuItem(
                  value: false,
                  child: Text('Suhbatni faqat mendan o‘chirish'),
                ),
                PopupMenuItem(
                  value: true,
                  child: Text('Suhbatni ikkala tomondan o‘chirish'),
                ),
              ],
        ),
      ],
      title: InkWell(
        onTap: _showOtherUserProfile,
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              foregroundImage:
                  image == null ? null : CachedNetworkImageProvider(image),
              onForegroundImageError: image == null ? null : (_, _) {},
              child: Text(name.isEmpty ? '?' : name.characters.first),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name.isEmpty ? 'Foydalanuvchi'.tr : name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                  if (Get.isRegistered<MessagesController>() &&
                      MediaQuery.textScalerOf(context).scale(14) < 19)
                    Obx(
                      () =>
                          Get.find<MessagesController>().online.contains(
                                _otherUser.id,
                              )
                              ? Text(
                                '● Onlayn'.tr,
                                style: const TextStyle(
                                  color: Color(0xff92fac5),
                                  fontSize: 12,
                                ),
                              )
                              : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
            if (_otherUser.verified)
              const Icon(
                Icons.verified,
                size: 17,
                color: Colors.lightBlueAccent,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openListing(int id) async {
    try {
      final post = await _apiController.fetchPostDetail(id);
      if (!mounted) return;
      if (post != null) {
        Get.to(() => PostDetailScreen(post: post));
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('E’lon ochilmadi'.tr)));
    }
  }

  Future<void> _suggest() async {
    prompt.text = _textController.text.characters.take(600).toString();
    final question = await showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text('AI javob taklifi'.tr),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Faqat quyidagi matn AI yordamchisiga yuboriladi va AI tarixida saqlanadi. Shaxsiy ma’lumotlarni olib tashlang.'
                        .tr,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: prompt,
                    maxLength: 600,
                    minLines: 2,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: 'Qanday javob yozmoqchisiz?'.tr,
                      suffixIcon: VoiceInput(prompt, limit: 600),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Bekor qilish'.tr),
              ),
              FilledButton(
                onPressed: () {
                  if (prompt.text.trim().isNotEmpty &&
                      prompt.text.characters.length <= 600) {
                    Navigator.pop(ctx, prompt.text.trim());
                  }
                },
                child: Text('AI ga yuborish'.tr),
              ),
            ],
          ),
    );

    if (mounted) prompt.clear();
    if (!mounted || question == null) return;
    setState(() => _suggesting = true);
    try {
      final response = await _apiController.sendAiChat(
        'Suhbatdoshga yuborish uchun qisqa, muloyim javob loyihasini tayyorla. Faqat javob matnini ber. Mazmuni: $question',
      );
      final rows = (response['data'] ?? response)['messages'] as List;
      final last = rows.last as Map;
      final suggestion = last['content']?.toString().trim() ?? '';
      if (last['role'] != 'assistant' ||
          suggestion.isEmpty ||
          suggestion.characters.length > 2000) {
        throw const FormatException();
      }
      if (!mounted) return;
      final insert = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text('Javob taklifi'.tr),
              content: SingleChildScrollView(child: SelectableText(suggestion)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Bekor qilish'.tr),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text('Matn maydoniga qo‘yish'.tr),
                ),
              ],
            ),
      );
      if (mounted && insert == true) {
        _textController.value = TextEditingValue(
          text: suggestion,
          selection: TextSelection.collapsed(offset: suggestion.length),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('AI javobini olib bo‘lmadi.'.tr)),
        );
      }
    } finally {
      if (mounted) setState(() => _suggesting = false);
    }
  }

  Future<void> _confirmDeleteConversation(bool forEveryone) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Suhbatni o‘chirish'),
            content: Text(
              forEveryone
                  ? 'Barcha xabarlar ikkala tomondan ham o‘chiriladi. Davom etasizmi?'
                  : 'Suhbat faqat sizning ro‘yxatingizdan o‘chiriladi. Davom etasizmi?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Bekor qilish'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('O‘chirish'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    try {
      await _apiController.deleteConversation(
        _room.id,
        forEveryone: forEveryone,
      );
      if (!mounted) return;
      if (Get.isRegistered<MessagesController>()) {
        await Get.find<MessagesController>().fetchMessages();
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) Get.snackbar('Xatolik', 'Suhbatni o‘chirib bo‘lmadi.');
    }
  }

  Future<void> _showOtherUserProfile() async {
    try {
      final profile = await _apiController.fetchPublicProfile(_otherUser.id);
      if (!mounted) return;
      final district = profile['district'] as Map?;
      final region = district?['region'] as Map?;
      final extended = profile['show_extended_profile'] == true;
      final name =
          '${profile['first_name'] ?? ''} ${profile['last_name'] ?? ''}'.trim();
      final colors = Theme.of(context).colorScheme;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (profileContext) => Scaffold(
                appBar: AppBar(title: const Text('Suhbatdosh profili')),
                body: SafeArea(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: CircleAvatar(
                          radius: 42,
                          backgroundColor: colors.primaryContainer,
                          child: Text(
                            name.isEmpty ? '?' : name[0].toUpperCase(),
                            style: TextStyle(
                              fontSize: 32,
                              color: colors.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: Text(
                          name.isEmpty ? 'Foydalanuvchi' : name,
                          style:
                              Theme.of(profileContext).textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          profile['verified'] == true
                              ? 'Tasdiqlangan akkaunt'
                              : 'Akkaunt',
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (district != null)
                        ListTile(
                          leading: const Icon(LucideIcons.mapPin),
                          title: const Text('Hudud'),
                          subtitle: Text(
                            '${district['name']}${region?['name'] == null ? '' : ', ${region?['name']}'}',
                          ),
                        ),
                      if (profile['createdAt'] != null)
                        ListTile(
                          leading: const Icon(LucideIcons.calendarDays),
                          title: const Text('A’zo bo‘lgan sana'),
                          subtitle: Text(
                            '${profile['createdAt']}'.split('T').first,
                          ),
                        ),
                      if (extended &&
                          '${profile['contact_email'] ?? ''}'.isNotEmpty)
                        ListTile(
                          leading: const Icon(LucideIcons.mail),
                          title: const Text('Email'),
                          subtitle: Text('${profile['contact_email']}'),
                        ),
                      if (extended && profile['birth_date'] != null)
                        ListTile(
                          leading: const Icon(LucideIcons.cake),
                          title: const Text('Tug‘ilgan sana'),
                          subtitle: Text('${profile['birth_date']}'),
                        ),
                      if (extended && profile['gender'] != null)
                        ListTile(
                          leading: const Icon(LucideIcons.userRound),
                          title: const Text('Jins'),
                          subtitle: Text('${profile['gender']}'),
                        ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(profileContext).pop(),
                        icon: const Icon(LucideIcons.messageCircle),
                        label: const Text('Suhbatga qaytish'),
                      ),
                    ],
                  ),
                ),
              ),
        ),
      );
    } catch (_) {
      Get.snackbar('Xatolik', 'Suhbatdosh profilini ochib bo‘lmadi.');
    }
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
            strokeWidth: 2,
          ),
        ),
      );
    }

    final query = searchTerm.trim().toLowerCase();
    final visible =
        _messages
            .where(
              (e) =>
                  query.isEmpty ||
                  '${e["content"] ?? ""}'.toLowerCase().contains(query),
            )
            .toList();
    final Post? post = _room.application?.post;
    final compact =
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.sizeOf(context).height < 530;
    return Column(
      children: [
        if (searchOpen)
          Padding(
            padding: const EdgeInsets.all(10),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => searchTerm = v),
              decoration: InputDecoration(
                hintText: 'Xabarlardan qidirish'.tr,
                suffixText: '${visible.length}',
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
        if (!searchOpen && !compact && _serviceOrder != null)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.3,
            ),
            child: SingleChildScrollView(child: _serviceOrderBanner(context)),
          ),
        if (!searchOpen &&
            !compact &&
            _serviceOrder == null &&
            post != null &&
            post.id > 0)
          Padding(
            padding: const EdgeInsets.all(10),
            child: AccountPanel([
              ListTile(
                leading: Icon(
                  post.postType == 'SERVICE'
                      ? Icons.build_outlined
                      : Icons.work_outline,
                  color: accountBlue,
                ),
                title: Text(
                  post.title ?? 'E’lon'.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  (post.status == 'APPROVED' && post.isOpen
                          ? 'Faol'
                          : 'Faol emas')
                      .tr,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openListing(post.id),
              ),
            ]),
          ),
        if (_page < _pages || _historyFailed)
          _olderLoading
              ? const LinearProgressIndicator()
              : TextButton(
                onPressed: _loadMessages,
                child: Text(
                  (_historyFailed
                          ? 'Qayta urinish'
                          : 'Avvalgi xabarlarni yuklash')
                      .tr,
                ),
              ),
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            reverse: true,
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final msg = visible[visible.length - 1 - index];
              final currentDate = _getDateString(msg['createdAt']);
              final previousDate =
                  index < visible.length - 1
                      ? _getDateString(
                        visible[visible.length - 1 - index - 1]['createdAt'],
                      )
                      : null;
              final showDate = currentDate != previousDate;
              return Column(
                children: [
                  if (showDate) _buildDateHeader(context, currentDate),
                  _buildMessageBubble(context, msg),
                ],
              );
            },
          ),
        ),
        if (!searchOpen) _buildInputField(context),
      ],
    );
  }

  Future<void> _sendTextMessage() async {
    final messageContent = _textController.text.trim();
    if (messageContent.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    final sent = await _socketService.sendMessage(
      chatRoomId: _room.id,
      content: messageContent,
    );
    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (!sent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Xabar tasdiqlanmadi. Suhbatni tekshiring.'.tr),
          ),
        );
      }
      if (sent && _textController.text.trim() == messageContent) {
        _textController.clear();
      }
    });
  }

  Future<void> _saveEditedMessage() async {
    final messageId = _editingMessageId;
    final content = _textController.text.trim();
    if (messageId == null || content.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    final saved = await _updateMessage(messageId, content);
    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (saved) {
        _editingMessageId = null;
        if (_textController.text.trim() == content) _textController.clear();
      }
    });
  }

  Widget _buildResumeMessageBubble(
    BuildContext context,
    Map<String, dynamic> msg,
  ) {
    final GlobalKey bubbleKey = GlobalKey();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final resume = msg['resume'];
    final isMe = msg['senderId'] == _currentUserId;
    final time = _formatTime(msg['createdAt']);
    final status = msg['status'] ?? 'sent';

    // Colors based on sender
    final cardColor = isMe ? accountBlue : colors.surfaceContainer;
    final titleColor = isMe ? colors.onPrimary : colors.onSurface;
    final subtitleColor = titleColor.withValues(alpha: 0.6);
    final iconColor = isMe ? colors.onPrimary : colors.primary;
    final timeColor = titleColor.withValues(alpha: 0.6);
    final borderColor = titleColor.withValues(alpha: 0.12);
    final headerColor = titleColor.withValues(alpha: 0.06);

    // Get user initials
    final user = isMe ? _currentUser : _otherUser;
    final firstNameInitial =
        (user.firstName?.isNotEmpty ?? false) ? user.firstName![0] : 'U';
    final lastNameInitial =
        (user.lastName?.isNotEmpty ?? false) ? user.lastName![0] : '';
    final initials = (firstNameInitial + lastNameInitial).toUpperCase();

    // Get experience preview
    final firstExperience =
        resume?.experience != null && resume!.experience!.isNotEmpty
            ? resume.experience![0]
            : null;

    // Get education preview
    final firstEducation =
        resume?.education != null && resume!.education!.isNotEmpty
            ? resume.education![0]
            : null;

    // "Dumcha" tomonidagi burchak kichikroq — matnli pufak bilan bir xil.
    final radius = BorderRadius.only(
      topLeft: Radius.circular(isMe ? 18 : 6),
      topRight: Radius.circular(isMe ? 6 : 18),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: cardColor,
              borderRadius: radius,
              border: Border.all(color: borderColor),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onLongPress: () => _showMessageOptions(context, msg, bubbleKey),
                key: bubbleKey,
                onTap: () => _showResumeDialog(context, resume: resume),
                splashColor: titleColor.withValues(alpha: 0.06),
                highlightColor: titleColor.withValues(alpha: 0.04),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header with user info and resume icon
                    Container(
                      padding: const EdgeInsets.all(12),
                      color: headerColor,
                      child: Row(
                        children: [
                          // User avatar
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: iconColor.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                initials,
                                style: TextStyle(
                                  color: iconColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // User name
                          Expanded(
                            child: Text(
                              '${user.firstName ?? ''} ${user.lastName ?? ''}'
                                  .trim(),
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: titleColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          // Resume icon
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: iconColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              LucideIcons.fileText,
                              color: iconColor,
                              size: 16,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Resume title
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      child: Text(
                        resume?.title ?? 'Rezyume'.tr,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: titleColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Experience preview
                    if (firstExperience != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.briefcase,
                              color: subtitleColor,
                              size: 14,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                firstExperience.position ?? '',
                                style: TextStyle(
                                  color: subtitleColor,
                                  fontSize: 12.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                    ],

                    // Education preview
                    if (firstEducation != null) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.graduationCap,
                              color: subtitleColor,
                              size: 14,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                firstEducation.degree ?? '',
                                style: TextStyle(
                                  color: subtitleColor,
                                  fontSize: 12.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    // Footer with time, status and tap hint
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 11),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Time and status
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                time,
                                style: TextStyle(
                                  color: timeColor,
                                  fontSize: 11,
                                ),
                              ),
                              if (isMe) ...[
                                const SizedBox(width: 5),
                                // Holat belgisi almashganda yumshoq oʼtish.
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 240),
                                  transitionBuilder:
                                      (child, animation) => FadeTransition(
                                        opacity: animation,
                                        child: ScaleTransition(
                                          scale: animation,
                                          child: child,
                                        ),
                                      ),
                                  child: Icon(
                                    status == 'seen'
                                        ? Icons.done_all
                                        : Icons.done,
                                    key: ValueKey(status == 'seen'),
                                    color:
                                        status == 'seen'
                                            ? titleColor
                                            : timeColor,
                                    size: 14,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          // Tap to view hint
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Ko‘rish'.tr,
                                style: TextStyle(
                                  color: subtitleColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                LucideIcons.chevronRight,
                                color: subtitleColor,
                                size: 13,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(BuildContext context, Map<String, dynamic> msg) {
    final isMe = msg['senderId'] == _currentUserId;
    final GlobalKey bubbleKey = GlobalKey();

    // Check if message has resume
    final hasResume = msg.containsKey('resume') && msg['resume'] != null;
    // Check if message has content text
    final hasContent = msg['content'] != null && msg['content']!.isNotEmpty;

    // If message has both resume and content, display both
    if (hasResume && hasContent) {
      return Column(
        crossAxisAlignment:
            isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          _buildResumeMessageBubble(context, msg),
          SizedBox(height: AppDimensions.paddingSmall),
          _buildTextMessageBubble(context, msg, bubbleKey),
        ],
      );
    }

    // If message has only resume, display resume bubble
    if (hasResume) {
      return _buildResumeMessageBubble(context, msg);
    }

    // Otherwise, display regular text message
    return _buildTextMessageBubble(context, msg, bubbleKey);
  }

  Widget _buildTextMessageBubble(
    BuildContext context,
    Map<String, dynamic> msg,
    GlobalKey bubbleKey,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isMe = msg['senderId'] == _currentUserId;
    final time = _formatTime(msg['createdAt']);
    final status = msg['status'] ?? 'sent';

    final bubbleColor =
        isMe ? colors.primary : colors.onSurface.withValues(alpha: 0.05);
    final bubbleTextColor = isMe ? colors.onPrimary : colors.onSurface;
    final timeColor = bubbleTextColor.withValues(alpha: 0.6);
    // "Dumcha" tomonidagi burchak kichikroq — shakl qatʼiy 0 emas,
    // yumshoq boʼlib qoladi.
    final radius = BorderRadius.only(
      topLeft: Radius.circular(isMe ? 18 : 6),
      topRight: Radius.circular(isMe ? 6 : 18),
      bottomLeft: const Radius.circular(18),
      bottomRight: const Radius.circular(18),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: Material(
            color: bubbleColor,
            borderRadius: radius,
            child: InkWell(
              key: bubbleKey,
              onLongPress: () {
                _showMessageOptions(context, msg, bubbleKey);
              },
              borderRadius: radius,
              splashColor: bubbleTextColor.withValues(alpha: 0.06),
              highlightColor: bubbleTextColor.withValues(alpha: 0.04),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                child: Column(
                  crossAxisAlignment:
                      isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg['content'] ?? '',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: bubbleTextColor,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          time,
                          style: TextStyle(color: timeColor, fontSize: 11),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 5),
                          // Holat belgisi almashganda yumshoq oʼtish.
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            transitionBuilder:
                                (child, animation) => FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  ),
                                ),
                            child: Icon(
                              status == 'seen' ? Icons.done_all : Icons.done,
                              key: ValueKey(status == 'seen'),
                              color:
                                  status == 'seen'
                                      ? bubbleTextColor
                                      : timeColor,
                              size: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isEditing = _editingMessageId != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Edit panel (shown only when editing)
        // Tahrirlash paneli yumshoq ochilib-yopiladi.
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child:
              !isEditing
                  ? const SizedBox(width: double.infinity)
                  : Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(
                        AppTheme.radiusControl,
                      ),
                      border: Border(
                        left: BorderSide(color: colors.primary, width: 2.5),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.pencil,
                                  color: colors.primary,
                                  size: 14,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  'Xabarni tahrirlash'.tr,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _editingMessageId = null;
                                  _textController.clear();
                                });
                              },
                              behavior: HitTestBehavior.opaque,
                              child: Icon(
                                LucideIcons.x,
                                color: colors.onSurface.withValues(alpha: 0.5),
                                size: 17,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Message preview
                        Text(
                          _messages.firstWhere(
                                (msg) => msg['id'] == _editingMessageId,
                                orElse: () => {'content': ''},
                              )['content'] ??
                              '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
        ),
        // Input field container
        Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          decoration: BoxDecoration(
            color: colors.surface,
            // Panel mazmundan nozik chiziq bilan ajraladi.
            border: Border(
              top: BorderSide(
                color: colors.onSurface.withValues(alpha: 0.07),
                width: 1,
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isEditing)
                IconButton(
                  tooltip: 'AI javob taklifi'.tr,
                  onPressed: _suggesting ? null : _suggest,
                  icon:
                      _suggesting
                          ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(
                            Icons.auto_awesome,
                            color: Color(0xff8953df),
                          ),
                ),
              IconButton(
                tooltip: 'Emoji',
                icon: const Icon(LucideIcons.smile),
                onPressed:
                    () => EmojiPickerSheet.show(context, _textController),
              ),
              Expanded(
                // Bezak mavzudagi `inputDecorationTheme` dan keladi.
                child: TextField(
                  controller: _textController,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  style: theme.textTheme.bodyMedium,
                  decoration: InputDecoration(
                    counterText: '',
                    hintText:
                        isEditing
                            ? 'Xabarni tahrirlash'.tr
                            : 'Xabar yozing...'.tr,
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: 13,
                      horizontal: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (isEditing) ...[
                // Update button
                _SendButton(
                  icon: LucideIcons.check,
                  onPressed: _saveEditedMessage,
                ),
              ] else ...[
                // Send button (normal mode)
                _SendButton(
                  icon: LucideIcons.send,
                  onPressed: _sendTextMessage,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChatScreen(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(context),
      body: SafeArea(top: false, child: _buildBody(context)),
    );
  }

  void _showMessageOptions(
    BuildContext context,
    Map<String, dynamic> msg,
    GlobalKey bubbleKey,
  ) {
    final RenderBox? renderBox =
        bubbleKey.currentContext?.findRenderObject() as RenderBox?;

    if (renderBox == null) return;

    final Offset offset = renderBox.localToGlobal(Offset.zero);
    final Size size = renderBox.size;

    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy,
        offset.dx + size.width,
        offset.dy + size.height,
      ),
      // Yuza va radius mavzudan keladi.
      color: Theme.of(context).colorScheme.surface,
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        side: BorderSide(
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.07),
        ),
      ),
      items: [
        if (msg['senderId'] == _currentUserId &&
            '${msg['content'] ?? ''}'.trim().isNotEmpty)
          PopupMenuItem<String>(
            value: 'edit',
            height: 46,
            child: Row(
              children: [
                Icon(
                  LucideIcons.pencil,
                  color: Theme.of(context).colorScheme.primary,
                  size: 17,
                ),
                const SizedBox(width: 12),
                Text(
                  'Xabarni tahrirlash'.tr,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        PopupMenuItem<String>(
          value: 'delete_self',
          height: 46,
          child: Row(
            children: [
              Icon(
                LucideIcons.trash2,
                color: Theme.of(context).colorScheme.error,
                size: 17,
              ),
              const SizedBox(width: 12),
              Text(
                'Faqat mendan o‘chirish'.tr,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
          ),
        ),
        if (msg['senderId'] == _currentUserId)
          const PopupMenuItem<String>(
            value: 'delete_everyone',
            child: Text('Ikkala tomondan o‘chirish'),
          ),
      ],
    ).then((value) {
      if (value == 'edit') {
        _editMessage(msg);
      } else if (value == 'delete_self' || value == 'delete_everyone') {
        _deleteMessage(msg, forEveryone: value == 'delete_everyone');
      }
    });
  }

  void _editMessage(Map<String, dynamic> msg) {
    setState(() {
      _editingMessageId = msg['id'];
      _textController.text = msg['content'] ?? '';
    });
    _scrollToBottom();
  }

  Future<bool> _updateMessage(int messageId, String newContent) async {
    try {
      final response = await _apiController.updateMessage(
        messageId,
        newContent,
      );

      if (response['success'] == true) {
        setState(() {
          final index = _messages.indexWhere((msg) => msg['id'] == messageId);
          if (index != -1) {
            _messages[index]['content'] = newContent;
          }
        });
        ShowToast.show('Muvaffaqiyat', 'Xabar tahrirlandi', 3, 1);
        return true;
      } else {
        ShowToast.show(
          'Xatolik',
          'Xabarni tahrirlashda xatolik yuz berdi',
          3,
          1,
        );
      }
    } catch (e) {
      debugPrint('Error updating message: $e');
      ShowToast.show('Xatolik', 'Xabarni tahrirlashda xatolik yuz berdi', 3, 1);
    }
    return false;
  }

  Future<void> _deleteMessage(
    Map<String, dynamic> msg, {
    required bool forEveryone,
  }) async {
    try {
      final response = await _apiController.deleteMessage(
        msg['id'],
        forEveryone: forEveryone,
      );

      if (response['success'] == true) {
        setState(() {
          _messages.removeWhere((m) => m['id'] == msg['id']);
        });
        ShowToast.show('Muvaffaqiyat', 'Xabar o\'chirildi', 3, 1);
      } else {
        ShowToast.show(
          'Xatolik',
          'Xabarni o\'chirishda xatolik yuz berdi',
          3,
          1,
        );
      }
    } catch (e) {
      debugPrint('Error deleting message: $e');
      ShowToast.show('Xatolik', 'Xabarni o\'chirishda xatolik yuz berdi', 3, 1);
    }
  }

  void _showResumeDialog(BuildContext context, {dynamic resume}) {
    resume ??= _room.application?.resume;

    showDialog(
      context: context,
      builder:
          (context) => Dialog.fullscreen(
            child: Builder(
              builder: (context) {
                final theme = Theme.of(context);
                final colors = theme.colorScheme;
                final sections = <Widget>[];

                // User header card
                sections.add(
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.onSurface.withValues(alpha: 0.035),
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: colors.primary.withValues(
                            alpha: 0.14,
                          ),
                          radius: 26,
                          child: Text(
                            (_otherUser.firstName?.isNotEmpty ?? false)
                                ? _otherUser.firstName![0].toUpperCase()
                                : 'U',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            _otherUser.firstName ?? 'User',
                            style: theme.textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                // Title card
                if (resume?.title != null && resume!.title!.isNotEmpty) {
                  sections.add(
                    _ResumeSection(
                      icon: LucideIcons.type,
                      title: 'Sarlavha'.tr,
                      children: [
                        Text(resume.title!, style: theme.textTheme.bodyLarge),
                      ],
                    ),
                  );
                }

                // Content card
                if (resume?.content != null && resume!.content!.isNotEmpty) {
                  sections.add(
                    _ResumeSection(
                      icon: LucideIcons.fileText,
                      title: 'Tarkib'.tr,
                      children: [
                        Text(
                          resume.content!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                // Education card
                if (resume?.education != null &&
                    resume!.education!.isNotEmpty) {
                  sections.add(
                    _ResumeSection(
                      icon: LucideIcons.graduationCap,
                      title: 'Ta\u2019lim'.tr,
                      children:
                          resume.education!
                              .map(
                                (edu) => _ResumeEntry(
                                  rows: [
                                    if (edu.degree != null)
                                      ('Daraja'.tr, edu.degree!),
                                    if (edu.field != null)
                                      ('Soha'.tr, edu.field!),
                                    if (edu.institution != null)
                                      ('Muassasa'.tr, edu.institution!),
                                    if (edu.period != null)
                                      ('Davri'.tr, edu.period!),
                                  ],
                                ),
                              )
                              .toList(),
                    ),
                  );
                }

                // Experience card
                if (resume?.experience != null &&
                    resume!.experience!.isNotEmpty) {
                  sections.add(
                    _ResumeSection(
                      icon: LucideIcons.briefcase,
                      title: 'Tajriba'.tr,
                      children:
                          resume.experience!
                              .map(
                                (exp) => _ResumeEntry(
                                  rows: [
                                    if (exp.position != null)
                                      ('Lavozim'.tr, exp.position!),
                                    if (exp.company != null)
                                      ('Kompaniya'.tr, exp.company!),
                                    if (exp.period != null)
                                      ('Davri'.tr, exp.period!),
                                    if (exp.description != null)
                                      ('Tavsif'.tr, exp.description!),
                                  ],
                                ),
                              )
                              .toList(),
                    ),
                  );
                }

                return Scaffold(
                  // Panel uslubi mavzudan keladi.
                  appBar: AppBar(
                    leading: IconButton(
                      icon: const Icon(LucideIcons.x),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    title: Text('Rezyume'.tr),
                  ),
                  body: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    itemCount: sections.length,
                    separatorBuilder:
                        (context, index) => const SizedBox(height: 12),
                    // Bo\u2018limlar ketma-ket, yumshoq ko\u2018tarilib chiqadi.
                    itemBuilder:
                        (context, index) => AppReveal(
                          delay: AppReveal.step(index),
                          child: sections[index],
                        ),
                  ),
                );
              },
            ),
          ),
    );
  }
}

/// Rezyume oynasidagi bitta bo\u2018lim kartasi.
class _ResumeSection extends StatelessWidget {
  const _ResumeSection({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: colors.primary),
              const SizedBox(width: 9),
              Text(
                title.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 0.9,
                  fontWeight: FontWeight.w600,
                  color: colors.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

/// Bo\u2018lim ichidagi bitta yozuv (ta\u2019lim yoki tajriba).
class _ResumeEntry extends StatelessWidget {
  const _ResumeEntry({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(AppTheme.radiusControl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: RichText(
                text: TextSpan(
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                  children: [
                    TextSpan(
                      text: '${row.$1}: ',
                      style: TextStyle(
                        color: colors.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                    TextSpan(text: row.$2),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Yuborish / saqlash tugmasi — bosilganda yengil kichrayadi.
class _SendButton extends StatefulWidget {
  const _SendButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AnimatedScale(
      scale: _pressed ? 0.92 : 1.0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: Material(
        color: colors.primary,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: widget.onPressed,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(widget.icon, color: colors.onPrimary, size: 19),
          ),
        ),
      ),
    );
  }
}
