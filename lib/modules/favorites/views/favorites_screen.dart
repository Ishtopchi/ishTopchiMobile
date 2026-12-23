import '../../ai/quick_assist.dart';
import '../../ai/voice_input.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/core/models/wish_list.dart';
import '../../../common/widgets/not_logged.dart';
import '../../../common/widgets/post_card.dart';
import '../../../config/theme/app_colors.dart';
import '../../main/views/post_detail_screen.dart';

part 'saved_card.dart';

const _navy = AppColors.primaryNavy;
const _jobs = {
  'ALL': 'Barchasi',
  'DAILY': 'Kunlik',
  'REMOTE': 'Masofaviy',
  'PART_TIME': 'Yarim stavka',
};
const _services = {
  'ALL': 'Barchasi',
  'AVAILABLE': 'Bo‘shman',
  'BUSY': 'Bandman',
  'INACTIVE': 'Faol emas',
};

String? _status(WishList item) {
  final states = {item.serviceAvailability, item.serviceProvider?.availability};
  final until = DateTime.tryParse(item.serviceAvailableUntil ?? '');
  if (until != null && !until.isAfter(DateTime.now())) return 'INACTIVE';
  if (item.isOpen == false ||
      (item.status != null && item.status != 'APPROVED') ||
      states.contains('INACTIVE')) {
    return 'INACTIVE';
  }
  if (states.contains('BUSY')) return 'BUSY';
  return states.contains('AVAILABLE') ? 'AVAILABLE' : null;
}

String _normalize(String input) =>
    input.toLowerCase().replaceAll(RegExp("[‘’ʻʼ'`]"), '').trim();

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.embedded = false});
  final bool embedded;
  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final funcs = Get.find<FuncController>();
  final api = Get.find<ApiController>();
  final search = TextEditingController();
  final removing = <int>{};
  final summaries = <int, Future<Map<String, dynamic>>>{};
  late bool grid = funcs.storage.read('favorites_grid') == true;
  late bool newest = funcs.storage.read('favorites_newest') != false;
  bool service = false, searching = false;
  String filter = 'ALL';
  WishList? similar;
  Map<String, String> get choices => service ? _services : _jobs;
  @override
  void initState() {
    super.initState();
    funcs.getToken();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && funcs.globalToken.isNotEmpty) api.fetchWishlist();
    });
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void matchSimilar(WishList item) => setState(() {
    reset();
    similar = item;
  });
  void reset() {
    search.clear();
    filter = 'ALL';
    similar = null;
    searching = false;
  }

  bool matches(WishList item, List<String> words) {
    if (filter != 'ALL' &&
        (service
                ? _status(item)
                : filter == 'PART_TIME'
                ? item.employmentType
                : item.jobType) !=
            filter) {
      return false;
    }
    final ref = similar;
    if (ref != null && (item.id == ref.id || relevance(item) == 0)) {
      return false;
    }
    final text = _normalize(
      [
        item.title,
        item.content,
        item.category?.title,
        item.district?.name,
        item.district?.region?.name,
        item.user?.firstName,
        item.user?.lastName,
      ].whereType<String>().join(' '),
    );
    return words.every(text.contains);
  }

  int relevance(WishList item) {
    final ref = similar;
    if (ref == null) return 0;
    return (ref.category?.id != null && ref.category?.id == item.category?.id
            ? 2
            : 0) +
        (ref.district?.id != null && ref.district?.id == item.district?.id
            ? 1
            : 0);
  }

  int compare(WishList a, WishList b) {
    final rank = relevance(b).compareTo(relevance(a));
    if (rank != 0) return rank;
    int date(WishList x) =>
        DateTime.tryParse(x.createdAt ?? '')?.millisecondsSinceEpoch ?? 0;
    final order = date(a).compareTo(date(b));
    return newest ? -order : order;
  }

  Future<void> remove(int id) async {
    if (!removing.add(id)) return;
    setState(() {});
    final ok = await api.removeFromWishlist(id);
    if (!mounted) return;
    setState(() => removing.remove(id));
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saqlanganlardan olib tashlab bo‘lmadi'.tr)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final body = Obx(() {
      if (funcs.globalToken.isEmpty) return const NotLogged();
      final items = funcs.wishList.toList();
      final busy = api.wishlistLoading.value;
      final failed = api.wishlistFailed.value;
      if (busy) summaries.clear();
      final lookup = simpleLookup(
        search.text,
        fallback: service ? 'SERVICE' : 'JOB',
      );
      final words = _normalize(
        lookup?.query ?? search.text,
      ).split(RegExp(r'\s+'));
      final jobs = items.where((e) => e.postType != 'SERVICE').length;
      final shown =
          items
              .where(
                (e) =>
                    (e.postType == 'SERVICE') == service && matches(e, words),
              )
              .toList()
            ..sort(compare);
      final columns =
          grid && MediaQuery.textScalerOf(context).scale(14) <= 21 ? 2 : 1;
      return RefreshIndicator(
        onRefresh: api.fetchWishlist,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                children: [
                  header(),
                  if (busy) const LinearProgressIndicator(),
                  if (failed)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Ro‘yxat yangilanmadi'.tr),
                        TextButton(
                          onPressed: api.fetchWishlist,
                          child: Text('Qayta urinish'.tr),
                        ),
                      ],
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${items.length} ${"ta saqlangan".tr}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            PopupMenuButton<bool>(
                              tooltip: 'Saralash'.tr,
                              initialValue: newest,
                              onSelected: (v) {
                                setState(() {
                                  newest = v;
                                  similar = null;
                                });
                                funcs.storage.write('favorites_newest', v);
                              },
                              itemBuilder:
                                  (_) => [
                                    for (final v in [true, false])
                                      PopupMenuItem(
                                        value: v,
                                        child: Text(
                                          (v ? 'Yangilari' : 'Eskilari').tr,
                                        ),
                                      ),
                                  ],
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text('${"Saralash".tr}  '),
                                    Text(
                                      (similar != null
                                              ? 'Moslari'
                                              : newest
                                              ? 'Yangilari'
                                              : 'Eskilari')
                                          .tr,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const Icon(Icons.arrow_drop_down),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        DecoratedBox(
                          decoration: surface(),
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: Row(
                              children: [
                                for (final v in [false, true])
                                  Expanded(
                                    child: pill(
                                      '${(v ? "Xizmatlar" : "Ishlar").tr} (${v ? items.length - jobs : jobs})',
                                      service == v,
                                      () {
                                        setState(() {
                                          service = v;
                                          filter = 'ALL';
                                          similar = null;
                                        });
                                      },
                                      tab: true,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        filters(),
                        if (similar != null)
                          InputChip(
                            label: Text(
                              '${"O‘xshash".tr} · ${similar!.title ?? ""}',
                              overflow: TextOverflow.ellipsis,
                            ),
                            onDeleted: () => setState(() => similar = null),
                          ),
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (shown.isEmpty && !(items.isEmpty && (busy || failed)))
              SliverToBoxAdapter(child: empty(items.isEmpty)),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                12,
                0,
                12,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              sliver: SliverList.builder(
                itemCount: (shown.length / columns).ceil(),
                itemBuilder:
                    (_, row) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (int i = 0; i < columns; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(
                              child:
                                  row * columns + i < shown.length
                                      ? card(
                                        shown[row * columns + i],
                                        columns == 2,
                                      )
                                      : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
              ),
            ),
          ],
        ),
      );
    });
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        titleTextStyle: Theme.of(
          context,
        ).appBarTheme.titleTextStyle?.copyWith(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        iconTheme: const IconThemeData(color: Colors.white),
        surfaceTintColor: Colors.transparent,
        title: Text('Saqlanganlar'.tr),
        actions: [
          IconButton(
            onPressed: api.fetchWishlist,
            tooltip: 'Saqlanganlarni yangilash'.tr,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: body,
    );
  }

  BoxDecoration surface() => BoxDecoration(
    color: Theme.of(context).colorScheme.surfaceContainer,
    borderRadius: BorderRadius.circular(20),
    boxShadow: const [
      BoxShadow(color: Color(0x10102B55), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );
  Widget pill(
    String label,
    bool selected,
    VoidCallback tap, {
    bool tab = false,
  }) => Semantics(
    selected: selected,
    child: TextButton(
      style: TextButton.styleFrom(
        backgroundColor:
            selected ? _navy : Theme.of(context).colorScheme.surfaceContainer,
        elevation: tab ? 0 : 2,
        shadowColor: const Color(0x33203967),
        side: BorderSide.none,
        foregroundColor:
            selected ? Colors.white : Theme.of(context).colorScheme.onSurface,
        padding: EdgeInsets.symmetric(horizontal: tab ? 6 : 9, vertical: 9),
        minimumSize: Size(0, tab ? 44 : 36),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tab ? 17 : 30),
        ),
      ),
      onPressed: tap,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w700, fontSize: tab ? 15 : 13),
      ),
    ),
  );
  Widget filters() => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 4,
    children: [
      for (final e in choices.entries)
        pill(e.value.tr, e.key == filter, () => setState(() => filter = e.key)),
    ],
  );
  Widget header() {
    final small =
        MediaQuery.sizeOf(context).width < 355 ||
        MediaQuery.textScalerOf(context).scale(14) > 16;
    return Container(
      color: _navy,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
      child: Column(
        children: [
          Row(
            children: [
              if (!small) ...[
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.favorite_border,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Saqlanganlar'.tr,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      'Ishlar va xizmatlar'.tr,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _navy,
                ),
                tooltip: 'Qidiruv'.tr,
                onPressed:
                    () => setState(() {
                      searching = !searching;
                      if (!searching) search.clear();
                    }),
                icon: Icon(searching ? Icons.close : Icons.search),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: _navy,
                ),
                tooltip: 'Filtrlash'.tr,
                onPressed: settings,
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          if (searching)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                controller: search,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surface,
                  hintText: 'Saqlanganlardan qidirish'.tr,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: VoiceInput(
                    search,
                    limit: 120,
                    changed: (_) => setState(() {}),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void settings() {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder:
          (ctx) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Filtrlash'.tr,
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  for (final e in choices.entries)
                    ListTile(
                      title: Text(e.value.tr),
                      trailing:
                          filter == e.key ? const Icon(Icons.check) : null,
                      onTap: () {
                        setState(() => filter = e.key);
                        Navigator.pop(ctx);
                      },
                    ),
                  const Divider(),
                  for (final v in [false, true])
                    ListTile(
                      leading: Icon(v ? Icons.grid_view : Icons.list),
                      title: Text((v ? 'Panjara' : 'Ro‘yxat').tr),
                      trailing: v == grid ? const Icon(Icons.check) : null,
                      onTap: () {
                        setState(() => grid = v);
                        funcs.storage.write('favorites_grid', v);
                        Navigator.pop(ctx);
                      },
                    ),
                  TextButton(
                    onPressed: () {
                      setState(reset);
                      Navigator.pop(ctx);
                    },
                    child: Text('Filtrlarni tozalash'.tr),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Widget empty(bool all) {
    final filtered =
        filter != 'ALL' || search.text.isNotEmpty || similar != null;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: const Color(0xffe1edff),
            child: Icon(
              filtered ? Icons.search_off : Icons.favorite_outline,
              size: 34,
              color: _navy,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            (filtered
                    ? 'Mos natija topilmadi'
                    : all
                    ? 'Hali saqlanganlar yo‘q'
                    : service
                    ? 'Saqlangan xizmatlar yo‘q'
                    : 'Saqlangan ishlar yo‘q')
                .tr,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (!filtered)
            Text(
              'Saqlash uchun e’londagi yurakchani bosing.'.tr,
              textAlign: TextAlign.center,
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              if (filtered) {
                setState(reset);
              } else if (widget.embedded) {
                funcs.setBarIndex(0);
              } else {
                Get.back();
              }
            },
            child: Text(
              (filtered ? 'Filtrlarni tozalash' : 'E’lonlarni ko‘rish').tr,
            ),
          ),
        ],
      ),
    );
  }
}
