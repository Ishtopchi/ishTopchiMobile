import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart' hide Data;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/not_logged.dart';
import '../../../config/routes/app_routes.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/chat_rooms.dart';

import '../../profile/views/account_ui.dart';
import '../controllers/messages_controller.dart';

String formatChatTime(String raw) {
  final date = DateTime.tryParse(raw)?.toLocal();
  if (date == null) return '';
  final now = DateTime.now();
  if (DateUtils.isSameDay(now, date)) {
    return '${date.hour.toString().padLeft(2, "0")}:${date.minute.toString().padLeft(2, "0")}';
  }
  if (DateUtils.isSameDay(DateTime(now.year, now.month, now.day - 1), date)) {
    return 'Kecha'.tr;
  }
  return '${date.day}.${date.month}.${date.year % 100}';
}

enum _Tab { all, jobs, services, archive }

const _names = ['Barchasi', 'E’lonlar', 'Xizmatlar', 'Arxiv'];

class _Chat {
  final dynamic room;
  final User other;
  final String subject;
  final _Tab type;
  final DateTime? time;
  _Chat(this.room, this.other, this.subject, this.type)
    : time = DateTime.tryParse(room.updatedAt);
  String get name =>
      [other.firstName, other.lastName].whereType<String>().join(' ').trim();
  String get preview =>
      ((room.lastMessage as String?)?.trim().isNotEmpty == true
              ? room.lastMessage
              : room.application?.message ?? '')
          .toString()
          .replaceAll('\n', ' ');
  int? get unread => room.unreadCount;
}

String _normalize(String text) =>
    text.toLowerCase().replaceAll(RegExp("[‘’ʻʼ']"), '').trim();

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});
  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final controller = Get.find<MessagesController>();
  final funcController = Get.find<FuncController>();
  final _pinnedPeople = <int>{}, archived = <int>{};
  int? _pinsForAccount;
  bool _deleting = false,
      searching = false,
      online = false,
      verified = false,
      unread = false;
  _Tab tab = _Tab.all;
  int days = 0, sort = 0;
  final search = TextEditingController();
  @override
  void initState() {
    super.initState();
    funcController.getToken();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void reset() {
    tab = _Tab.all;
    days = sort = 0;
    online = verified = unread = searching = false;
    search.clear();
  }

  void restore(int id) {
    if (_pinsForAccount == id) return;
    _pinsForAccount = id;
    reset();
    for (final pair in [('pinned', _pinnedPeople), ('archived', archived)]) {
      pair.$2
        ..clear()
        ..addAll(
          (GetStorage().read<List<dynamic>>('${pair.$1}_chats_$id') ?? [])
              .whereType<int>(),
        );
    }
  }

  List<_Chat> chats(Data data, int id) {
    final items = <int, _Chat>{};
    void add(dynamic room, Post? post) {
      if (room.user1.id != id && room.user2.id != id) return;
      final service = controller.services[room.id];
      final type =
          service != null || post?.postType == 'SERVICE'
              ? _Tab.services
              : post != null && post.id > 0
              ? _Tab.jobs
              : _Tab.all;
      items[room.id] = _Chat(
        room,
        room.user1.id == id ? room.user2 : room.user1,
        service ?? post?.title ?? '',
        type,
      );
    }

    for (final group in data.postOwnerRooms) {
      for (final r in group.chatRooms) {
        add(r, group.post);
      }
    }
    for (final r in data.applicationRooms) {
      add(r, r.application.post);
    }
    for (final r in data.otherRooms) {
      add(r, r.application?.post);
    }
    return items.values.toList()..sort(
      (a, b) => (b.time?.millisecondsSinceEpoch ?? 0).compareTo(
        a.time?.millisecondsSinceEpoch ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    if (funcController.globalToken.isEmpty) return const NotLogged();
    final id = funcController.userMe.value.data?.id;
    final data = controller.chatRoomsModel.value?.data;
    final failed = controller.loadFailed.value,
        busy = controller.isLoading.value;
    if (id == null) {
      return Center(
        child: TextButton(
          onPressed:
              funcController.isLoading.value
                  ? null
                  : controller.apiController.getMe,
          child: Text('Profilni yangilash'.tr),
        ),
      );
    }
    restore(id);
    final all = data == null ? <_Chat>[] : chats(data, id);
    final available = all.any((e) => e.unread != null);
    final live = controller.online.toSet();
    final groups = <int, Set<int>>{};
    final counts = {for (final t in _Tab.values) t: <int>{}};
    final shown = <int, _Chat>{};
    final badges = <int, int>{};
    final since = DateTime.now().subtract(Duration(days: days));
    final words = _normalize(search.text).split(RegExp(r'\s+'));
    for (final e in all) {
      final peer = e.other.id;
      (groups[peer] ??= <int>{}).add(e.room.id);
      final hidden = archived.contains(peer);
      counts[hidden ? _Tab.archive : _Tab.all]!.add(peer);
      if (!hidden) counts[e.type]!.add(peer);
      if (hidden != (tab == _Tab.archive) ||
          ((tab == _Tab.jobs || tab == _Tab.services) && tab != e.type)) {
        continue;
      }
      badges[peer] = (badges[peer] ?? 0) + (e.unread ?? 0);
      if (online && !live.contains(peer) ||
          verified && !e.other.verified ||
          unread && available && (e.unread ?? 0) == 0 ||
          days > 0 && (e.time == null || e.time!.isBefore(since))) {
        continue;
      }
      final text = _normalize('${e.name} ${e.subject} ${e.preview}');
      if (words.every(text.contains)) shown.putIfAbsent(peer, () => e);
    }
    final rows =
        shown.values.toList()..sort((a, b) {
          final pin =
              (_pinnedPeople.contains(b.other.id) ? 1 : 0) -
              (_pinnedPeople.contains(a.other.id) ? 1 : 0);
          if (pin != 0) return pin;
          if (sort == 2) {
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          }
          final time = (b.time?.millisecondsSinceEpoch ?? 0).compareTo(
            a.time?.millisecondsSinceEpoch ?? 0,
          );
          return sort == 1 ? -time : time;
        });
    return RefreshIndicator(
      onRefresh: controller.fetchMessages,
      child: ListView.builder(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: rows.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                Container(
                  color: accountNavy,
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (MediaQuery.sizeOf(context).width >= 350) ...[
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.7,
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: const Icon(
                                LucideIcons.messageCircle,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Chatlar'.tr,
                                  style: const TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  'Xabarlar va murojaatlar'.tr,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final isSearch in [true, false])
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: accountNavy,
                              ),
                              tooltip: (isSearch ? 'Qidiruv' : 'Filtrlash').tr,
                              onPressed:
                                  isSearch
                                      ? () => setState(() {
                                        searching = !searching;
                                        if (!searching) search.clear();
                                      })
                                      : () => filters(available),
                              icon:
                                  isSearch
                                      ? Icon(
                                        searching ? Icons.close : Icons.search,
                                      )
                                      : Badge(
                                        isLabelVisible:
                                            days > 0 ||
                                            online ||
                                            verified ||
                                            unread ||
                                            sort != 0,
                                        child: const Icon(Icons.tune),
                                      ),
                            ),
                        ],
                      ),
                      if (searching)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: TextField(
                            autofocus: true,
                            controller: search,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Theme.of(context).colorScheme.surface,
                              hintText: 'Suhbatlarni qidirish'.tr,
                              prefixIcon: const Icon(Icons.search),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (busy) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      for (final t in _Tab.values)
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor:
                                t == tab
                                    ? accountNavy
                                    : Theme.of(
                                      context,
                                    ).colorScheme.surfaceContainer,
                            elevation: 2,
                            shadowColor: const Color(0x33203967),
                            side: BorderSide.none,
                            shape: const StadiumBorder(),
                            foregroundColor:
                                t == tab
                                    ? Colors.white
                                    : Theme.of(context).colorScheme.onSurface,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => setState(() => tab = t),
                          child: Text(
                            '${_names[t.index].tr} (${counts[t]!.length})',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (failed)
                  TextButton.icon(
                    onPressed: controller.fetchMessages,
                    icon: const Icon(Icons.refresh),
                    label: Text('Suhbatlar yuklanmadi. Qayta urinish'.tr),
                  ),
                if (!busy && !failed && rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        const Icon(
                          LucideIcons.messagesSquare,
                          size: 46,
                          color: accountBlue,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          (all.isEmpty
                                  ? 'Hozircha suhbatlar yo‘q'
                                  : 'Suhbat topilmadi')
                              .tr,
                        ),
                        if (all.isNotEmpty)
                          TextButton(
                            onPressed: () => setState(reset),
                            child: Text('Filtrlarni tozalash'.tr),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          }
          final e = rows[index - 1];
          final peer = e.other.id;
          return _tile(
            e,
            live.contains(peer),
            badges[peer] ?? 0,
            () =>
                _showConversationActions(context, peer, groups[peer]!.toList()),
          );
        },
      ),
    );
  });
  Widget _tile(_Chat e, bool active, int unreadCount, VoidCallback menu) {
    final peer = e.other.id;
    final picture = e.other.profilePicture;
    final url =
        picture == null || picture.isEmpty
            ? null
            : Uri.parse(
              const String.fromEnvironment(
                'ISHTOPCHI_API_BASE_URL',
                defaultValue: 'https://ishtopchi.uz/api',
              ),
            ).resolve(picture).toString();
    final title = e.name.isEmpty ? 'Foydalanuvchi'.tr : e.name;
    final service = e.type == _Tab.services;
    final compact =
        MediaQuery.sizeOf(context).width < 350 ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: service ? const Color(0xffd7f9db) : const Color(0xffe1edff),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Wrap(
        spacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
            service ? LucideIcons.wrench : LucideIcons.briefcaseBusiness,
            size: 14,
            color: service ? const Color(0xff006431) : accountBlue,
          ),
          Text(
            (service ? 'Xizmat' : 'Ish e’loni').tr,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: service ? const Color(0xff006431) : accountBlue,
            ),
          ),
        ],
      ),
    );
    final time = Text(
      formatChatTime(e.room.updatedAt),
      style: Theme.of(context).textTheme.bodySmall,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: AccountPanel([
        InkWell(
          onLongPress: menu,
          onTap: () async {
            await Get.toNamed(AppRoutes.messagesDetail, arguments: e.room);
            if (mounted) controller.fetchMessages();
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 2, 12),
            child: Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      foregroundImage:
                          url == null ? null : CachedNetworkImageProvider(url),
                      onForegroundImageError: url == null ? null : (_, _) {},
                      child: Text(title.characters.first.toUpperCase()),
                    ),
                    if (active)
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            color: Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                          if (e.other.verified)
                            const Icon(
                              Icons.verified,
                              color: accountBlue,
                              size: 16,
                            ),
                          if (_pinnedPeople.contains(peer))
                            const Icon(LucideIcons.pin, size: 14),
                          if (e.type != _Tab.all) badge,
                        ],
                      ),
                      if (e.subject.isNotEmpty)
                        Text(
                          e.subject,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (e.preview.isNotEmpty)
                        Text(
                          e.preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withValues(alpha: .8),
                            fontWeight:
                                unreadCount > 0 ? FontWeight.bold : null,
                          ),
                        ),
                      if (compact) time,
                    ],
                  ),
                ),
                Column(
                  children: [
                    if (!compact) time,
                    if (unreadCount > 0)
                      Badge(
                        backgroundColor: accountBlue,
                        label: Text('$unreadCount'),
                      ),
                  ],
                ),
                IconButton(
                  tooltip: 'Amallar'.tr,
                  icon: const Icon(Icons.more_vert, size: 20),
                  onPressed: menu,
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Future<void> filters(bool available) async {
    var t = tab, d = days, s = sort, o = online, v = verified, u = unread;
    var query = search.text;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, change) => SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    0,
                    18,
                    24 + MediaQuery.viewInsetsOf(ctx).bottom,
                  ),
                  child: SafeArea(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Qidiruv va filtr'.tr,
                          style: Theme.of(ctx).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          initialValue: query,
                          onChanged: (value) => query = value,
                          decoration: InputDecoration(
                            hintText: 'Ism, e’lon yoki oxirgi xabar'.tr,
                            prefixIcon: const Icon(Icons.search),
                          ),
                        ),
                        for (final group in [
                          'Chat turi',
                          'Muddati',
                          'Saralash',
                        ]) ...[
                          const SizedBox(height: 16),
                          Text(
                            group.tr,
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final a
                                  in (group == 'Chat turi'
                                          ? _names
                                          : group == 'Muddati'
                                          ? [
                                            'Barcha vaqt',
                                            '24 soat',
                                            '7 kun',
                                            '30 kun',
                                          ]
                                          : [
                                            'Yangilari',
                                            'Eskilari',
                                            'Ism bo‘yicha',
                                          ])
                                      .asMap()
                                      .entries)
                                ChoiceChip(
                                  label: Text(a.value.tr),
                                  selected:
                                      a.key ==
                                      (group == 'Chat turi'
                                          ? t.index
                                          : group == 'Muddati'
                                          ? [0, 1, 7, 30].indexOf(d)
                                          : s),
                                  onSelected:
                                      (_) => change(() {
                                        if (group == 'Chat turi') {
                                          t = _Tab.values[a.key];
                                        } else if (group == 'Muddati') {
                                          d = [0, 1, 7, 30][a.key];
                                        } else {
                                          s = a.key;
                                        }
                                      }),
                                ),
                            ],
                          ),
                        ],
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Faqat onlayn foydalanuvchilar'.tr),
                          value: o,
                          onChanged: (x) => change(() => o = x),
                        ),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('Tasdiqlangan foydalanuvchilar'.tr),
                          value: v,
                          onChanged: (x) => change(() => v = x),
                        ),
                        if (available)
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('O‘qilmagan'.tr),
                            value: u,
                            onChanged: (x) => change(() => u = x),
                          ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text('Qo‘llash'.tr),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text('Tozalash'.tr),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
    if (mounted && ok != null) {
      setState(() {
        if (!ok) {
          reset();
          return;
        }
        tab = t;
        days = d;
        sort = s;
        online = o;
        verified = v;
        unread = u;
        searching = query.isNotEmpty;
        search.text = query;
      });
    }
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
                  leading: const Icon(Icons.archive_outlined),
                  title: Text(
                    (archived.contains(otherId)
                            ? 'Arxivdan chiqarish'
                            : 'Arxivga olish')
                        .tr,
                  ),
                  onTap: () => Navigator.pop(sheetContext, 'archive'),
                ),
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
    if (action == 'archive') {
      setState(() {
        if (!archived.add(otherId)) archived.remove(otherId);
      });
      await GetStorage().write(
        'archived_chats_$_pinsForAccount',
        archived.toList(),
      );
    } else if (action == 'pin') {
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
