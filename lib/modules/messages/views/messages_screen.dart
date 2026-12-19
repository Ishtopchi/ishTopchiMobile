import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/utils/breakpoints.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/not_logged.dart';
import '../../../config/routes/app_routes.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/chat_rooms.dart';
import '../../../core/utils/salary_format.dart';
import '../controllers/messages_controller.dart';

/// Suhbatlar roʻyxati.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final MessagesController controller = Get.find<MessagesController>();
  String _query = '';
  final _pinnedPeople = <int>{};
  int? _pinsForAccount;
  bool _deleting = false;

  final FuncController funcController = Get.find<FuncController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: AppContentWidth(child: _buildBody(context)));
  }

  Widget _buildBody(BuildContext context) {
    if (funcController.getToken() == null || funcController.getToken() == '') {
      return NotLogged();
    }

    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }
      if (controller.loadFailed.value &&
          controller.chatRoomsModel.value == null) {
        return AppEmptyState(
          icon: LucideIcons.wifiOff,
          title: 'Suhbatlar yuklanmadi',
          message: 'Internetni tekshirib, qayta urinib ko‘ring',
          actionLabel: 'Qayta yuklash',
          onAction: controller.fetchMessages,
        );
      }
      if (controller.chatRoomsModel.value == null) {
        return _buildEmptyState();
      }

      final currentUserId = funcController.userMe.value.data?.id ?? 0;
      if (_pinsForAccount != currentUserId) {
        _pinsForAccount = currentUserId;
        _pinnedPeople
          ..clear()
          ..addAll(
            (GetStorage().read<List<dynamic>>('pinned_chats_$currentUserId') ??
                    [])
                .whereType<int>(),
          );
      }
      final data = controller.chatRoomsModel.value!.data;
      final conversations = <({dynamic room, String subject})>[
        for (final group in data.postOwnerRooms)
          for (final room in group.chatRooms)
            (room: room, subject: group.post.title ?? 'E’lon'),
        for (final room in data.applicationRooms)
          (room: room, subject: room.application.post.title ?? 'E’lon'),
        for (final room in data.otherRooms)
          (room: room, subject: room.application?.post.title ?? 'Suhbat'),
      ];
      conversations.sort(
        (a, b) =>
            (b.room.updatedAt as String).compareTo(a.room.updatedAt as String),
      );
      final roomsByPerson = <int, List<int>>{};
      for (final conversation in conversations) {
        final room = conversation.room;
        final otherId =
            room.user1.id == currentUserId
                ? room.user2.id as int
                : room.user1.id as int;
        roomsByPerson.putIfAbsent(otherId, () => []).add(room.id as int);
      }
      final seenPeople = <int>{};
      final visibleConversations =
          conversations.where((conversation) {
            final otherId =
                conversation.room.user1.id == currentUserId
                    ? conversation.room.user2.id as int
                    : conversation.room.user1.id as int;
            return seenPeople.add(otherId);
          }).toList();
      visibleConversations.sort((a, b) {
        final aId =
            a.room.user1.id == currentUserId
                ? a.room.user2.id as int
                : a.room.user1.id as int;
        final bId =
            b.room.user1.id == currentUserId
                ? b.room.user2.id as int
                : b.room.user1.id as int;
        final pinOrder =
            (_pinnedPeople.contains(bId) ? 1 : 0) -
            (_pinnedPeople.contains(aId) ? 1 : 0);
        return pinOrder != 0
            ? pinOrder
            : (b.room.updatedAt as String).compareTo(
              a.room.updatedAt as String,
            );
      });
      final query = _query.trim().toLowerCase();
      final filtered =
          visibleConversations.where((conversation) {
            final room = conversation.room;
            final User other =
                room.user1.id == currentUserId ? room.user2 : room.user1;
            return query.isEmpty ||
                '${other.firstName ?? ''} ${other.lastName ?? ''} ${conversation.subject} '
                        '${room.lastMessage ?? ''}'
                    .toLowerCase()
                    .contains(query);
          }).toList();
      if (visibleConversations.isEmpty) {
        return _buildEmptyState();
      }
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Suhbatlarni qidirish',
                prefixIcon: const Icon(LucideIcons.search),
              ),
            ),
          ),
          Expanded(
            child:
                filtered.isEmpty
                    ? AppEmptyState(
                      icon: LucideIcons.searchX,
                      title: 'Suhbat topilmadi',
                      message: 'Boshqa ism yoki e’lon nomini kiriting',
                    )
                    : ListView(
                      // Oxirgi suhbat pastki suzuvchi panel ostida qolmasin.
                      padding: EdgeInsets.fromLTRB(
                        16,
                        12,
                        16,
                        24 + MediaQuery.paddingOf(context).bottom,
                      ),
                      children: [
                        for (final conversation in filtered)
                          _ConversationTile(
                            room: conversation.room,
                            subject: conversation.subject,
                            currentUserId: currentUserId,
                            pinned: _pinnedPeople.contains(
                              conversation.room.user1.id == currentUserId
                                  ? conversation.room.user2.id as int
                                  : conversation.room.user1.id as int,
                            ),
                            onLongPress: () {
                              final otherId =
                                  conversation.room.user1.id == currentUserId
                                      ? conversation.room.user2.id as int
                                      : conversation.room.user1.id as int;
                              _showConversationActions(
                                context,
                                otherId,
                                roomsByPerson[otherId] ?? [],
                              );
                            },
                          ),
                      ],
                    ),
          ),
        ],
      );
    });
  }

  Widget _buildEmptyState() {
    return AppEmptyState(
      icon: LucideIcons.messageSquare,
      title: "Hozircha xabarlar yo'q".tr,
      message: "Xabarlar bo'lishi uchun e'lonlarga ariza yuboring".tr,
    );
  }

  void _togglePin(int otherId) {
    setState(() {
      if (!_pinnedPeople.add(otherId)) _pinnedPeople.remove(otherId);
    });
    GetStorage().write(
      'pinned_chats_${_pinsForAccount ?? 0}',
      _pinnedPeople.toList(),
    );
  }

  Future<void> _showConversationActions(
    BuildContext context,
    int otherId,
    List<int> roomIds,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder:
          (sheetContext) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(
                    _pinnedPeople.contains(otherId)
                        ? LucideIcons.pinOff
                        : LucideIcons.pin,
                  ),
                  title: Text(
                    _pinnedPeople.contains(otherId)
                        ? 'Qadashni olib tashlash'
                        : 'Qadash',
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'pin'),
                ),
                ListTile(
                  leading: Icon(
                    LucideIcons.trash2,
                    color: Theme.of(sheetContext).colorScheme.error,
                  ),
                  title: const Text('Suhbatni o‘chirish'),
                  onTap: () => Navigator.pop(sheetContext, 'delete'),
                ),
              ],
            ),
          ),
    );
    if (!mounted) return;
    if (action == 'pin') {
      _togglePin(otherId);
    } else if (action == 'delete') {
      await _confirmDeleteConversation(roomIds, otherId);
    }
  }

  Future<void> _confirmDeleteConversation(
    List<int> roomIds,
    int otherId,
  ) async {
    if (_deleting || roomIds.isEmpty) return;
    final scope = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Suhbatni o‘chirish'),
            content: const Text(
              'Bu odam bilan suhbatlarni kim uchun o‘chirasiz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Bekor qilish'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'self'),
                child: const Text('Faqat men uchun'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, 'everyone'),
                child: const Text('Ikkala taraf uchun'),
              ),
            ],
          ),
    );
    if (scope == null || !mounted) return;
    _deleting = true;
    try {
      for (final roomId in roomIds) {
        await controller.apiController.deleteConversation(
          roomId,
          forEveryone: scope == 'everyone',
        );
      }
      _pinnedPeople.remove(otherId);
      await GetStorage().write(
        'pinned_chats_${_pinsForAccount ?? 0}',
        _pinnedPeople.toList(),
      );
      await controller.fetchMessages();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Suhbatni o‘chirib bo‘lmadi. Qayta urinib ko‘ring.'),
          ),
        );
      }
      await controller.fetchMessages();
    } finally {
      _deleting = false;
    }
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.room,
    required this.subject,
    required this.currentUserId,
    required this.pinned,
    required this.onLongPress,
  });

  final dynamic room;
  final String subject;
  final int currentUserId;
  final bool pinned;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final User other = room.user1.id == currentUserId ? room.user2 : room.user1;
    final name = '${other.firstName ?? ''} ${other.lastName ?? ''}'.trim();
    final picture = other.profilePicture?.trim();
    const apiBase = String.fromEnvironment(
      'ISHTOPCHI_API_BASE_URL',
      defaultValue: 'https://ishtopchi.uz/api',
    );
    final imageUrl =
        picture == null || picture.isEmpty
            ? null
            : Uri.tryParse(picture)?.hasScheme == true
            ? picture
            : Uri.parse(apiBase)
                .resolve('/${picture.replaceFirst(RegExp(r'^/+'), '')}')
                .toString();
    final colors = Theme.of(context).colorScheme;
    final preview =
        (room.lastMessage as String?)?.trim().isNotEmpty == true
            ? (room.lastMessage as String).trim().replaceAll('\n', ' ')
            : (room.application?.message as String?)?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        tileColor: colors.surfaceContainer,
        leading: CircleAvatar(
          backgroundColor: colors.primary.withValues(alpha: 0.12),
          backgroundImage:
              imageUrl == null ? null : CachedNetworkImageProvider(imageUrl),
          child:
              imageUrl == null
                  ? Text(name.isEmpty ? '?' : name[0].toUpperCase())
                  : null,
        ),
        title: Text(
          name.isEmpty ? 'Foydalanuvchi' : name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          preview.isEmpty ? subject : '$subject · $preview',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatChatTime(room.updatedAt as String),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (pinned) const Icon(LucideIcons.pin, size: 14),
          ],
        ),
        onTap: () => Get.toNamed(AppRoutes.messagesDetail, arguments: room),
        onLongPress: onLongPress,
      ),
    );
  }
}

/// Roʻyxat boʻlimining sarlavhasi.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text(
      text,
      style: theme.textTheme.labelSmall?.copyWith(
        fontSize: 11.5,
        letterSpacing: 1.2,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
      ),
    );
  }
}

/// Kartaning umumiy qobigʻi.
class _RoomShell extends StatelessWidget {
  const _RoomShell({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(AppTheme.radiusCard);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: colors.onSurface.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Eʼlon egasining suhbatlari.
class _PostOwnerRoomCard extends StatelessWidget {
  const _PostOwnerRoomCard({required this.room});

  final PostOwnerRoom room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.6);

    final post = room.post;
    final chatCount = room.chatRooms.length;
    final latestChat = room.chatRooms.isNotEmpty ? room.chatRooms.first : null;
    final time = latestChat != null ? formatChatTime(latestChat.createdAt) : '';

    return _RoomShell(
      onTap: () => Get.toNamed(AppRoutes.postOwnerDetail, arguments: room),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 72,
              height: 72,
              child: _PostImage(url: post.pictureUrl),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title ?? 'Noma’lum'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                if (post.salaryFrom != null || post.salaryTo != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${formatSalary(post.salaryFrom)} – ${formatSalary(post.salaryTo)} UZS',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colors.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(LucideIcons.messageCircle, size: 13, color: muted),
                    const SizedBox(width: 5),
                    Text(
                      '$chatCount ${chatCount == 1 ? 'chat' : 'chats'}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12,
                        color: muted,
                      ),
                    ),
                    if (time.isNotEmpty) ...[
                      const Spacer(),
                      Text(
                        time,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Arizaga tegishli suhbat.
class _ApplicationRoomCard extends StatelessWidget {
  const _ApplicationRoomCard({required this.room, required this.currentUserId});

  final ApplicationRoom room;
  final int currentUserId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.6);

    final otherUser = room.user1.id == currentUserId ? room.user2 : room.user1;
    final sender =
        '${otherUser.firstName ?? ''} ${otherUser.lastName ?? ''}'.trim();
    final senderInitial = sender.isNotEmpty ? sender[0].toUpperCase() : '?';
    final preview = room.application.message ?? '';
    final time = formatChatTime(room.createdAt);

    return _RoomShell(
      onTap: () => Get.toNamed(AppRoutes.messagesDetail, arguments: room),
      child: Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: colors.primary.withValues(alpha: 0.14),
            backgroundImage:
                otherUser.profilePicture != null
                    ? NetworkImage(otherUser.profilePicture!)
                    : null,
            child:
                otherUser.profilePicture == null
                    ? Text(
                      senderInitial,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: colors.primary,
                      ),
                    )
                    : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sender,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    color: muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Eʼlon surati yoki uning oʻrnidagi belgi.
class _PostImage extends StatelessWidget {
  const _PostImage({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final placeholder = colors.onSurface.withValues(alpha: 0.06);

    Widget fallback() => Container(
      color: placeholder,
      alignment: Alignment.center,
      child: Icon(
        LucideIcons.imageOff,
        size: 22,
        color: colors.onSurface.withValues(alpha: 0.3),
      ),
    );

    if (url == null || url!.isEmpty) return fallback();

    return CachedNetworkImage(
      imageUrl: 'https://ishtopchi.uz$url',
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 220),
      placeholder: (context, _) => Container(color: placeholder),
      errorWidget: (context, _, _) => fallback(),
    );
  }
}

/// Suhbat vaqtini qisqa koʻrinishda beradi.
String formatChatTime(String createdAt) {
  try {
    final dateTime = DateTime.parse(createdAt).toLocal();
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0) {
      // Today, show time
      return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else {
      // For older dates, show date
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    }
  } catch (e) {
    return createdAt; // Fallback to original string
  }
}
