import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:ishtopchi/core/models/wish_list.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/not_logged.dart';
import '../../../common/widgets/post_card.dart';

/// Foydalanuvchi saqlab qoʻygan eʼlonlar.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.embedded = false});

  /// MainScreen ichidagi tab sifatida ishlatilganda ikkinchi AppBar yasamaydi.
  final bool embedded;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  String _query = '';
  String _workFilter = 'ALL';
  bool _searchOpen = false;
  bool _newestFirst = true;

  static const _workFilters = <(String, String)>[
    ('ALL', 'Barchasi'), ('DAILY', 'Kunlik'), ('REMOTE', 'Masofaviy'), ('PART_TIME', 'Yarim stavka'),
  ];
  static const _serviceFilters = <(String, String)>[
    ('ALL', 'Barchasi'), ('AVAILABLE', 'Bo‘shman'), ('BUSY', 'Bandman'), ('INACTIVE', 'Faol emas'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final api = Get.find<ApiController>();
      final funcs = Get.find<FuncController>();
      if ((funcs.getToken() ?? '').isNotEmpty) api.fetchWishlist();
    });
  }

  bool _matches(WishList post) {
    final query = _query.trim().toLowerCase();
    final textMatches =
        query.isEmpty ||
        '${post.title ?? ''} ${post.content ?? ''} ${post.category?.title ?? ''} '
                '${post.district?.name ?? ''}'
            .toLowerCase()
            .contains(query);
    final typeMatches = _category == 1
        ? post.serviceProvider?.availability == _workFilter || _workFilter == 'ALL'
        : switch (_workFilter) {
            'DAILY' => post.jobType == 'DAILY',
            'REMOTE' => post.jobType == 'REMOTE',
            'PART_TIME' => post.employmentType == 'PART_TIME',
            _ => true,
          };
    return textMatches && typeMatches;
  }

  @override
  Widget build(BuildContext context) {
    final funcs = Get.find<FuncController>();
    if ((funcs.getToken() ?? '').isEmpty) {
      return widget.embedded
          ? const Scaffold(body: SafeArea(child: NotLogged()))
          : AppScreen(title: 'Saqlanganlar'.tr, child: const NotLogged());
    }

    final content = Obx(() {
      final allPosts = funcs.wishList.toList();
      final workPosts = allPosts.where((post) => post.postType != 'SERVICE').toList();
      final servicePosts = allPosts.where((post) => post.postType == 'SERVICE').toList();
      final selectedPosts = _category == 1 ? servicePosts : workPosts;
      final posts = selectedPosts.where(_matches).toList();
      posts.sort((a, b) {
        final aDate = DateTime.tryParse(a.createdAt ?? '') ?? DateTime(1970);
        final bDate = DateTime.tryParse(b.createdAt ?? '') ?? DateTime(1970);
        return _newestFirst ? bDate.compareTo(aDate) : aDate.compareTo(bDate);
      });
      final noFilter = _workFilter == 'ALL' && _query.trim().isEmpty;

      if (funcs.isLoading.value && allPosts.isEmpty) {
        return const Center(child: CircularProgressIndicator());
      }

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: _buildSearchAndControls(context, allPosts.length),
          ),
          _buildCategoryTabs(context, workPosts.length, servicePosts.length),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: _buildFilterChips(context),
          ),
          Expanded(
            child:
                posts.isEmpty
                    ? AppEmptyState(
                      icon: LucideIcons.heart,
                      title:
                          noFilter
                              ? 'Saqlangan postlar yo‘q'.tr
                              : 'Mos e’lon topilmadi'.tr,
                      message:
                          noFilter
                              ? 'Saqlangan postlar yo‘q tavsifi'.tr
                              : 'Qidiruv yoki filtrni o‘zgartirib ko‘ring'.tr,
                      actionLabel:
                          noFilter ? 'Asosiy sahifaga o‘tish'.tr : null,
                      actionIcon:
                          noFilter ? const Icon(LucideIcons.arrowLeft) : null,
                      onAction: noFilter ? () => funcs.setBarIndex(0) : null,
                    )
                    : funcs.isGridView.value
                    ? GridView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 112),
                      gridDelegate: PostCard.gridDelegate(context),
                      itemCount: posts.length,
                      itemBuilder:
                          (context, index) => AppReveal(
                            delay: AppReveal.step(index),
                            child: PostCard(post: posts[index], mePost: false),
                          ),
                    )
                    : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 112),
                      itemCount: posts.length,
                      itemBuilder:
                          (context, index) => AppReveal(
                            delay: AppReveal.step(index),
                            child: PostCard(post: posts[index], mePost: false),
                          ),
                    ),
          ),
        ],
      );
    });

    return widget.embedded
        ? Scaffold(body: SafeArea(child: content))
        : AppScreen(title: 'Saqlanganlar'.tr, child: content);
  }

  int _category = 0;

  Widget _buildSearchAndControls(BuildContext context, int count) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: AnimatedCrossFade(
                duration: const Duration(milliseconds: 180),
                crossFadeState:
                    _searchOpen
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                firstChild: Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(LucideIcons.heart, color: colors.onPrimary),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Saqlanganlar'.tr,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Ishlar va xizmatlar'.tr,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurface.withValues(alpha: .6),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                secondChild: TextField(
                  autofocus: true,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'E’lonlarni qidirish'.tr,
                    prefixIcon: const Icon(LucideIcons.search),
                    suffixIcon: IconButton(
                      onPressed:
                          () => setState(() {
                            _query = '';
                            _searchOpen = false;
                          }),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ),
                ),
                sizeCurve: Curves.easeOut,
              ),
            ),
            if (!_searchOpen) ...[
              const SizedBox(width: 8),
              _RoundAction(
                icon: LucideIcons.search,
                tooltip: 'Qidirish'.tr,
                onTap: () => setState(() => _searchOpen = true),
              ),
              const SizedBox(width: 7),
              _RoundAction(
                icon:
                    Get.find<FuncController>().isGridView.value
                        ? LucideIcons.list
                        : LucideIcons.grid2x2,
                tooltip:
                    Get.find<FuncController>().isGridView.value
                        ? 'Ro‘yxat ko‘rinishi'.tr
                        : 'Katakcha ko‘rinishi'.tr,
                onTap: () => Get.find<FuncController>().isGridView.toggle(),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              '$count ${'ta saqlangan'.tr}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              'Saralash:'.tr,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurface.withValues(alpha: .6),
              ),
            ),
            const SizedBox(width: 4),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _newestFirst ? 'newest' : 'oldest',
                isDense: true,
                items: [
                  DropdownMenuItem(
                    value: 'newest',
                    child: Text('Yangilari'.tr),
                  ),
                  DropdownMenuItem(value: 'oldest', child: Text('Eskilari'.tr)),
                ],
                onChanged:
                    (value) => setState(() => _newestFirst = value != 'oldest'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCategoryTabs(BuildContext context, int workCount, int serviceCount) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHighest.withValues(alpha: .7),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            _CategoryButton(
              label: 'Ishlar'.tr,
              count: workCount,
              selected: _category == 0,
              onTap: () => setState(() { _category = 0; _workFilter = 'ALL'; }),
            ),
            _CategoryButton(
              label: 'Xizmatlar'.tr,
              count: serviceCount,
              selected: _category == 1,
              onTap: () => setState(() { _category = 1; _workFilter = 'ALL'; }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: (_category == 1 ? _serviceFilters : _workFilters).length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (value, label) = (_category == 1 ? _serviceFilters : _workFilters)[index];
          final selected = _workFilter == value;
          return ChoiceChip(
            label: Text(label.tr),
            selected: selected,
            onSelected: (_) => setState(() => _workFilter = value),
            showCheckmark: false,
            labelStyle: TextStyle(
              color: selected ? colors.onPrimary : colors.onSurface,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12,
            ),
            selectedColor: colors.primary,
            backgroundColor: colors.surfaceContainerHighest.withValues(
              alpha: .5,
            ),
            side: BorderSide.none,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          );
        },
      ),
    );
  }

  Widget _emptyServices(BuildContext context) {
    return AppEmptyState(
      icon: LucideIcons.briefcaseBusiness,
      title: 'Xizmat e’lonlari hozircha mavjud emas'.tr,
      message: 'Saqlanganlar orasida xizmat turi bo‘yicha e’lonlar yo‘q.'.tr,
      actionLabel: 'Ishlar'.tr,
      actionIcon: const Icon(LucideIcons.arrowLeft),
      onAction: () => setState(() => _category = 0),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surfaceContainerHighest.withValues(alpha: .7),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 42, height: 42, child: Icon(icon, size: 19)),
        ),
      ),
    );
  }
}

class _CategoryButton extends StatelessWidget {
  const _CategoryButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Material(
        color: selected ? colors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Center(
              child: Text(
                '${label.tr} ($count)',
                style: TextStyle(
                  color: selected ? colors.onPrimary : colors.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
