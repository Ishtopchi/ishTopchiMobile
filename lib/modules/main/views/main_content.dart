import 'dart:async';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ishtopchi/modules/main/views/skeleton_post_card.dart';
import 'package:ishtopchi/modules/main/views/map_posts_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/ai_assist_button.dart';
import '../../../common/widgets/post_card.dart';
import '../../../common/widgets/refresh_component.dart';
import '../../../config/theme/app_dimensions.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/utils/breakpoints.dart';
import '../../../core/utils/salary_format.dart';

/// Asosiy lenta: qidiruv, filtr paneli va eʼlonlar roʻyxati.
///
/// Ilgari butun ekran bitta 1200 qatorlik `build` metodida edi va har bir
/// maydonga `InputDecoration` qoʻlda yozilgan edi. Endi bezak mavzudan
/// keladi, qismlar esa alohida metodlarga ajratilgan.
///
/// `StatelessWidget` dan `StatefulWidget` ga oʻtkazildi: `RefreshController`
/// va `ScrollController` avval har bir qayta qurishda yangidan yaratilib,
/// hech qachon `dispose` qilinmasdi.
class MainContent extends StatefulWidget {
  const MainContent({super.key, this.focusSearch = false});

  /// Qidiruv tabiga kirilganda qidiruv maydoniga fokus beradi.
  final bool focusSearch;

  @override
  State<MainContent> createState() => _MainContentState();
}

class _MainContentState extends State<MainContent> {
  final FuncController funcController = Get.find<FuncController>();
  final ApiController apiController = Get.find<ApiController>();
  final RefreshController refreshController = RefreshController(
    initialRefresh: false,
  );
  final ScrollController scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();

  /// Qidiruv soʻrovini kechiktirish taymeri.
  ///
  /// Har bir harfda soʻrov yuborilmaydi: yozish toʻxtagach bir marta
  /// yuboriladi. Avval har bosishda roʻyxat tozalanib, tarmoqqa yangi
  /// soʻrov ketardi va yozish paytida ekran qotib qolardi.
  Timer? _searchDebounce;
  bool _serviceSearchSelected = false;
  late final Worker _serviceListingsSync = ever<int>(
    funcController.serviceListingsRevision,
    (_) {
      if (mounted && _searchPostType == 'SERVICE') _reloadFromStart();
    },
  );

  String? get _searchPostType {
    if (funcController.mainFeedFilter.value == 'SERVICE') return 'SERVICE';
    if (funcController.mainFeedFilter.value == 'JOB' ||
        funcController.jobType.value != null) {
      return 'JOB';
    }
    // Asosiy qidiruv barcha eʼlonlarni qamrab oladi. "ish" va "xizmat"
    // kabi so‘zlardan turini server aniqlaydi.
    return null;
  }

  void _selectMainFeedFilter(String value) {
    final next = funcController.mainFeedFilter.value == value ? 'ALL' : value;
    setState(() {
      funcController.mainFeedFilter.value = next;
      _serviceSearchSelected = next == 'SERVICE';
      funcController.serviceSearchMode.value = _serviceSearchSelected;
      funcController.jobType.value =
          const {'FULL_TIME', 'DAILY', 'REMOTE'}.contains(next) ? next : null;
      funcController.employmentType.value = null;
      funcController.selectedCategory.value = null;
      if (next != 'SERVICE') funcController.serviceAvailability.value = null;
    });
    apiController
        .fetchCategories(categoryType: next == 'SERVICE' ? 'SERVICE' : 'JOB')
        .then((categories) {
          if (mounted) funcController.categories.assignAll(categories);
        });
    _reloadFromStart();
  }

  /// Qidiruv matni. Boshlangʻich qiymat kontrollerdan olinadi — ekran
  /// qayta qurilganda yozilgan soʻz yoʻqolmaydi.
  late final TextEditingController _searchController = TextEditingController(
    text: funcController.searchQuery.value,
  );
  late final Worker _searchSync = ever<String>(funcController.searchQuery, (
    value,
  ) {
    if (_searchController.text != value) {
      _searchController.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
  });

  @override
  void initState() {
    super.initState();
    _serviceListingsSync;
    _serviceSearchSelected =
        widget.focusSearch && funcController.serviceSearchMode.value;
    if (widget.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
      apiController
          .fetchCategories(
            categoryType:
                funcController.mainFeedFilter.value == 'SERVICE'
                    ? 'SERVICE'
                    : 'JOB',
          )
          .then((categories) {
            if (mounted) funcController.categories.assignAll(categories);
          });
    }
  }

  @override
  void dispose() {
    _serviceListingsSync.dispose();
    _searchDebounce?.cancel();
    _searchSync.dispose();
    refreshController.dispose();
    scrollController.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // Refresh hodisasi
  Future<void> _onRefresh() async {
    funcController.currentPage.value = 1;
    funcController.hasMore.value = true;
    funcController.posts.clear();
    await apiController.fetchPosts(
      search: funcController.searchQuery.value,
      page: 1,
      postType: _searchPostType,
    );
    refreshController.refreshCompleted();
  }

  // Infinite scroll hodisasi
  Future<void> _onLoading() async {
    if (funcController.hasMore.value && !funcController.isLoading.value) {
      funcController.currentPage.value++;
      await apiController.fetchPosts(
        page: funcController.currentPage.value,
        search: funcController.searchQuery.value,
        postType: _searchPostType,
      );
    }
    refreshController.loadComplete();
  }

  /// Filtrlarni qoʻllagach lentani boshidan yuklash.
  Future<void> _reloadFromStart() async {
    funcController.currentPage.value = 1;
    funcController.posts.clear();
    funcController.hasMore.value = true;
    await apiController.fetchPosts(
      page: 1,
      search: funcController.searchQuery.value,
      postType: _searchPostType,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keng ekranda lenta chetdan chetga choʻzilmaydi — kartalar
    // oʻqiladigan ustunda qoladi. Telefonda hech narsa oʻzgarmaydi.
    final serviceUnavailable =
        widget.focusSearch &&
        _serviceSearchSelected &&
        !ApiController.serviceApiEnabled;

    return AppContentWidth(
      child:
          serviceUnavailable
              ? CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _buildFeedHeaderContent(context)),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: AppEmptyState(
                      icon: LucideIcons.wrench,
                      title: 'Xizmat bo‘limi tayyorlanmoqda'.tr,
                      message:
                          'Xizmat e’lonlari server qismi yangilangach shu yerda ko‘rinadi.'
                              .tr,
                      actionLabel: 'Ishlar'.tr,
                      actionIcon: const Icon(LucideIcons.arrowLeft),
                      onAction: () {
                        setState(() {
                          _serviceSearchSelected = false;
                          funcController.serviceSearchMode.value = false;
                        });
                        _reloadFromStart();
                      },
                    ),
                  ),
                ],
              )
              : RefreshComponent(
                refreshController: refreshController,
                scrollController: scrollController,
                onRefresh: _onRefresh,
                onLoading: _onLoading,
                enablePullUp: funcController.hasMore.value,
                // Qidiruv, tur tanlash va natijalar bitta scroll ichida.
                // Pastga aylantirganda eʼlonlar ketma-ket ochiladi.
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _buildFeedHeaderContent(context)),
                    Obx(() {
                      if (funcController.isLoading.value &&
                          funcController.posts.isEmpty) {
                        return _buildList(
                          context,
                          itemCount: 6,
                          builder: (context, index) => const SkeletonPostCard(),
                        );
                      }

                      if (funcController.posts.isEmpty) {
                        return SliverToBoxAdapter(
                          child: AppEmptyState(
                            icon: LucideIcons.fileText,
                            title: 'Postlar mavjud emas'.tr,
                            message: 'Postlar topilmadi tavsifi'.tr,
                            actionLabel: 'Qayta yuklash'.tr,
                            actionIcon: const Icon(LucideIcons.refreshCw),
                            onAction: _onRefresh,
                          ),
                        );
                      }

                      return _buildList(
                        context,
                        itemCount: funcController.posts.length,
                        builder: (context, index) {
                          final post = funcController.posts[index];
                          return AppReveal(
                            delay: AppReveal.step(index),
                            child: PostCard(post: post, mePost: false),
                          );
                        },
                      );
                    }),
                  ],
                ),
              ),
    );
  }

  Widget _buildFeedHeaderContent(BuildContext context) {
    return Column(
      children: [
        if (widget.focusSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: _buildSearchTypeSwitch(context),
          ),
        // Ilgari joylashuv, eʼlonlar soni, filtr va koʻrinish tugmasi
        // bitta qatorga tiqilgan edi — tuman nomi uzun boʻlsa, qolganlari
        // siqilib qolardi. Endi har birining oʻz joyi bor: qidiruv va
        // filtr bir qatorda, natija va koʻrinish ikkinchisida.
        if (widget.focusSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: AppReveal(child: _buildSearchRow(context)),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _buildMapShortcut(context),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppReveal(child: _buildSearchRow(context)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Obx(() => _buildHomeCategoryTiles(context)),
          ),
        ],
        if (widget.focusSearch) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: AiAssistButton(
              purpose: 'SEARCH',
              prompt: () => _searchController.text,
              onUse: (text) {
                final query = text.trim().split('\n').first;
                _searchController.text =
                    query.length > 120 ? query.substring(0, 120) : query;
                _onSearchChanged(_searchController.text);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Obx(() => _buildQuickCategories(context)),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 16, 12),
          child: AppReveal(
            delay: AppReveal.step(1),
            child:
                widget.focusSearch
                    ? _buildRecommendedHeader(context)
                    : _buildHomeFeedHeader(context),
          ),
        ),
      ],
    );
  }

  Widget _buildHomeCategoryTiles(BuildContext context) {
    final selected = funcController.mainFeedFilter.value;
    const categories = <(String, String, IconData, Color)>[
      ('FULL_TIME', 'Doimiy ish', LucideIcons.briefcaseBusiness, Color(0xFF284D88)),
      ('SERVICE', 'Xizmatlar', LucideIcons.wrench, Color(0xFF188E83)),
      ('DAILY', 'Kunlik ish', LucideIcons.calendarDays, Color(0xFFD49326)),
      ('REMOTE', 'Masofaviy ish', LucideIcons.laptop, Color(0xFF7454B0)),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < categories.length; i++) ...[
          if (i > 0) const SizedBox(width: 7),
          Expanded(
            child: _HomeTypeCard(
              label: categories[i].$2,
              icon: categories[i].$3,
              accent: categories[i].$4,
              selected: selected == categories[i].$1,
              onTap: () => _selectMainFeedFilter(categories[i].$1),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMapShortcut(BuildContext context) {
    return Material(
      color: const Color(0xFF0A2A66),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap:
            () => Get.to(
              () => MapPostsScreen(
                search: funcController.searchQuery.value,
                postType: _searchPostType,
              ),
            ),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 17, vertical: 15),
          child: Row(
            children: [
              Icon(LucideIcons.map, color: Colors.white, size: 23),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Xaritadan qidirish',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(LucideIcons.arrowRight, color: Colors.white, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeFeedHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: .55);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Obx(
                () => Text(
                  switch (funcController.mainFeedFilter.value) {
                    'FULL_TIME' => 'Doimiy ishlar'.tr,
                    'SERVICE' => 'Xizmatlar'.tr,
                    'DAILY' => 'Kunlik ishlar'.tr,
                    'REMOTE' => 'Masofaviy ishlar'.tr,
                    'JOB' => 'Ish e’lonlari'.tr,
                    _ => 'So‘nggi e’lonlar'.tr,
                  },
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Obx(
                () => Text(
                  '${funcController.totalPosts.value} ${'ta e’lon'.tr}',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            ],
          ),
        ),
        Obx(() => funcController.mainFeedFilter.value == 'ALL'
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: 'Barcha e’lonlar',
                onPressed: () => _selectMainFeedFilter('ALL'),
                icon: const Icon(LucideIcons.rotateCcw, size: 18),
              )),
        const SizedBox(width: 5),
        Obx(() => _ViewToggle(
              isGrid: funcController.isGridView.value,
              onChanged: (grid) => funcController.isGridView.value = grid,
            )),
      ],
    );
  }

  Widget _buildSearchTypeSwitch(BuildContext context) {
    return _buildMainFeedFilters(context);
  }

  Widget _buildMainFeedFilters(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const options = <(String, String, IconData)>[
      ('FULL_TIME', 'Doimiy ishlar', LucideIcons.briefcaseBusiness),
      ('SERVICE', 'Xizmatlar', LucideIcons.wrench),
      ('DAILY', 'Kunlik ishlar', LucideIcons.calendarDays),
      ('REMOTE', 'Masofaviy ishlar', LucideIcons.laptop),
    ];
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (value, label, icon) = options[index];
          final selected = funcController.mainFeedFilter.value == value;
          return ChoiceChip(
            avatar: Icon(icon, size: 16),
            label: Text(label.tr),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => _selectMainFeedFilter(value),
            selectedColor: colors.primary,
            backgroundColor: colors.surfaceContainerHighest.withValues(
              alpha: .6,
            ),
            side: BorderSide.none,
            labelStyle: TextStyle(
              color: selected ? colors.onPrimary : colors.onSurface,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuickCategories(BuildContext context) {
    final categories = funcController.categories.take(8).toList();
    if (categories.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _CategoryShortcut(
              title: 'Barchasi'.tr,
              icon: LucideIcons.layoutGrid,
              selected: funcController.selectedCategory.value == null,
              onTap: () {
                funcController.selectedCategory.value = null;
                _reloadFromStart();
              },
            );
          }
          final category = categories[index - 1];
          final id = category['id'] as int?;
          final title = category['title']?.toString() ?? '';
          final icons = [
            LucideIcons.wrench,
            LucideIcons.zap,
            LucideIcons.camera,
            LucideIcons.hammer,
            LucideIcons.paintbrush,
            LucideIcons.palette,
            LucideIcons.truck,
            LucideIcons.layoutGrid,
          ];
          return _CategoryShortcut(
            title: title,
            icon: icons[(index - 1) % icons.length],
            selected: id != null && funcController.selectedCategory.value == id,
            onTap:
                id == null
                    ? null
                    : () {
                      funcController.selectedCategory.value = id;
                      _reloadFromStart();
                    },
          );
        },
      ),
    );
  }

  Widget _buildRecommendedHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (_serviceSearchSelected
                        ? 'Tavsiya etilgan xizmatlar'
                        : 'Tavsiya etilgan ishlar')
                    .tr,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Obx(
                () => Text(
                  '${_groupDigits(funcController.totalPosts.value)} ${'ta e’lon'.tr}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurface.withValues(alpha: .58),
                  ),
                ),
              ),
            ],
          ),
        ),
        Obx(
          () => _ViewToggle(
            isGrid: funcController.isGridView.value,
            onChanged: (grid) => funcController.isGridView.value = grid,
          ),
        ),
      ],
    );
  }

  /// Qidiruv matni oʻzgarganda lentani boshidan yuklash.
  ///
  /// Soʻrov kechiktiriladi: yozish davom etayotganda tarmoqqa hech narsa
  /// ketmaydi va roʻyxat bezovta qilinmaydi. Foydalanuvchi toʻxtagach
  /// (yoki "qidirish" tugmasini bosgach) natija bir marta yuklanadi.
  void _onSearchChanged(String value) {
    funcController.searchQuery.value = value;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 400),
      () => _loadSearchResults(value),
    );
  }

  /// Qidiruv natijalarini birinchi sahifadan yuklash.
  Future<void> _loadSearchResults(String value) async {
    funcController.currentPage.value = 1;
    funcController.hasMore.value = true;
    funcController.posts.clear();
    await apiController.fetchPosts(
      search: value,
      page: 1,
      postType: _searchPostType,
    );
    refreshController.refreshCompleted();
  }

  Future<void> _saveCurrentSearch() async {
    if (funcController.getToken()?.isNotEmpty != true) {
      Get.snackbar('Kirish kerak', 'Qidiruvni saqlash uchun akkauntga kiring');
      return;
    }
    try {
      await apiController.saveSearch(
        query: _searchController.text,
        postType: _searchPostType,
        regionId: funcController.selectedRegion.value,
        districtId: funcController.selectedDistrict.value,
      );
      Get.snackbar('Saqlandi', 'Mos yangi e’lonlar haqida xabar olasiz');
    } catch (_) {
      Get.snackbar(
        'Saqlanmadi',
        'Bu qidiruv oldin saqlangan yoki tarmoqda xato bor',
      );
    }
  }

  Future<void> _showSavedSearches() async {
    if (funcController.getToken()?.isNotEmpty != true) {
      Get.snackbar(
        'Kirish kerak',
        'Saqlangan qidiruvlar uchun akkauntga kiring',
      );
      return;
    }
    List<Map<String, dynamic>> searches;
    try {
      searches = await apiController.fetchSavedSearches();
    } catch (_) {
      Get.snackbar('Xatolik', 'Saqlangan qidiruvlarni yuklab bo‘lmadi');
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder:
          (sheetContext) => StatefulBuilder(
            builder:
                (sheetContext, sheetSetState) => SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Saqlangan qidiruvlar',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 12),
                        if (searches.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text('Hozircha saqlangan qidiruv yo‘q'),
                          ),
                        ...searches.map(
                          (search) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            title: Text(
                              (search['query']?.toString().isNotEmpty == true)
                                  ? search['query'].toString()
                                  : 'Barcha e’lonlar',
                            ),
                            subtitle: Text(
                              search['post_type'] == 'SERVICE'
                                  ? 'Xizmatlar'
                                  : search['post_type'] == 'JOB'
                                  ? 'Ish e’lonlari'
                                  : 'Barcha e’lonlar',
                            ),
                            trailing: IconButton(
                              tooltip: 'O‘chirish',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                try {
                                  await apiController.deleteSavedSearch(
                                    search['id'] as int,
                                  );
                                  sheetSetState(() => searches.remove(search));
                                } catch (_) {
                                  Get.snackbar(
                                    'Xatolik',
                                    'Qidiruvni o‘chirib bo‘lmadi',
                                  );
                                }
                              },
                            ),
                            onTap: () async {
                              Navigator.of(sheetContext).pop();
                              final regionId = search['region_id'] as int?;
                              final districtId = search['district_id'] as int?;
                              funcController.selectedRegion.value =
                                  regionId ?? -1;
                              funcController.selectedDistrict.value =
                                  districtId;
                              if (regionId != null) {
                                final districts = await apiController
                                    .fetchDistricts(regionId);
                                funcController.districts.assignAll(districts);
                              }
                              final service = search['post_type'] == 'SERVICE';
                              funcController.mainFeedFilter.value =
                                  service ? 'SERVICE' : 'ALL';
                              funcController.serviceSearchMode.value = service;
                              setState(() => _serviceSearchSelected = service);
                              final query = search['query']?.toString() ?? '';
                              _searchController.text = query;
                              funcController.searchQuery.value = query;
                              await _loadSearchResults(query);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
  }

  /// Faol filtrlar soni — filtr tugmasidagi belgi uchun.
  int get _activeFilterCount =>
      [
        funcController.selectedRegion.value,
        funcController.selectedDistrict.value,
        funcController.selectedCategory.value,
        funcController.employmentType.value,
        funcController.sortPrice.value,
        funcController.minPrice.value,
        funcController.maxPrice.value,
        funcController.jobType.value,
      ].where((value) => value != null).length;

  /// Qidiruv maydoni va filtr tugmasi.
  Widget _buildSearchRow(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.5);

    // Filtr tugmasi qidiruv maydoni bilan bir balandlikda turadi — shrift
    // kattalashganda ham.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              maxLength: 120,
              style: Theme.of(context).textTheme.bodyLarge,
              textInputAction: TextInputAction.search,
              // Bezak mavzudagi `inputDecorationTheme` dan keladi.
              decoration: InputDecoration(
                hintText: 'Kasb yoki xizmatni qidiring'.tr,
                counterText: '',
                prefixIcon: Icon(LucideIcons.search, size: 19, color: muted),
                // Matn boʻlsa — tozalash tugmasi yumshoq paydo boʻladi.
                suffixIcon: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, _) {
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder:
                          (child, animation) => ScaleTransition(
                            scale: animation,
                            child: FadeTransition(
                              opacity: animation,
                              child: child,
                            ),
                          ),
                      child:
                          value.text.isEmpty
                              ? const SizedBox.shrink()
                              : IconButton(
                                key: const ValueKey('clear'),
                                tooltip: 'Tozalash'.tr,
                                icon: Icon(
                                  LucideIcons.x,
                                  size: 17,
                                  color: muted,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  _searchDebounce?.cancel();
                                  funcController.searchQuery.value = '';
                                  _loadSearchResults('');
                                },
                              ),
                    );
                  },
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 15,
                ),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          const SizedBox(width: 10),
          Obx(
            () => _FilterButton(
              activeCount: _activeFilterCount,
              onTap: () => _showFilterDialog(context),
            ),
          ),
        ],
      ),
    );
  }

  /// Eʼlonlar soni, joylashuv va koʻrinish almashtirgichi.
  Widget _buildList(
    BuildContext context, {
    required int itemCount,
    required Widget Function(BuildContext, int) builder,
  }) {
    // Yuklash paneli oʻchirilgan boʻlsa, oxirgi karta suzuvchi pastki
    // panel ostida qolmasligi uchun uning balandligicha boʻshliq.
    final bottomInset =
        funcController.hasMore.value
            ? 0.0
            : MediaQuery.paddingOf(context).bottom;
    final padding = EdgeInsets.fromLTRB(8, 0, 8, 16 + bottomInset);

    final sliver =
        funcController.isGridView.value
            ? SliverGrid(
              gridDelegate: PostCard.gridDelegate(context),
              delegate: SliverChildBuilderDelegate(
                builder,
                childCount: itemCount,
              ),
            )
            : SliverList(
              delegate: SliverChildBuilderDelegate(
                builder,
                childCount: itemCount,
              ),
            );

    return SliverPadding(padding: padding, sliver: sliver);
  }

  // ── Filtr varagʻi ──────────────────────────────────────────────────

  /// One visible choice maps to the appropriate API filter field.
  /// The last flag identifies employment type rather than job type.
  static const List<(String, String, bool)> _workTypes = [
    ('FULL_TIME', 'To‘liq ish kuni', false),
    ('TEMPORARY', 'Vaqtinchalik ish', false),
    ('REMOTE', 'Masofaviy ish', false),
    ('DAILY', 'Kunlik ish', false),
    ('PROJECT_BASED', 'Loyihaviy ish', false),
    ('INTERNSHIP', 'Amaliyot', false),
    ('PART_TIME', 'Yarim stavka', true),
    ('SHIFT_BASED', 'Smenali ish', true),
    ('FLEXIBLE', 'Moslashuvchan ish', true),
    ('REGULAR_SCHEDULE', 'Doimiy jadval', true),
  ];

  /// "Qoʻllash" bosilgandan keyin lenta yuklanayotgani.
  final RxBool _applyingFilters = false.obs;

  void _showFilterDialog(BuildContext context) {
    // Filtrni ochishning o‘zi hududni tanlab qo‘ymasligi kerak.
    if (funcController.regions.isEmpty) {
      apiController.fetchRegions().then((regions) {
        funcController.regions.assignAll(regions);
      });
    }
    final selectedRegion = funcController.selectedRegion.value;
    if (selectedRegion != null &&
        selectedRegion > 0 &&
        funcController.districts.isEmpty) {
      apiController.fetchDistricts(selectedRegion).then((districts) {
        funcController.districts.assignAll(districts);
      });
    }
    if (funcController.categories.isEmpty) {
      apiController.fetchCategories().then((categories) {
        funcController.categories.assignAll(categories);
      });
    }

    // Markazdagi oyna oʻrniga pastdan chiqadigan varaq: bosh barmoq
    // yetadigan joyda, roʻyxat uzun boʻlsa ham tugmalar koʻrinib turadi.
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _buildFilterSheet(context),
    );
  }

  Widget _buildFilterSheet(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final media = MediaQuery.of(context);

    return Padding(
      // Klaviatura ochilganda varaq uning ustiga koʻtariladi.
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: media.size.height * 0.88),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 10, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtrlash'.tr,
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip:
                        MaterialLocalizations.of(context).closeButtonTooltip,
                    icon: Icon(
                      LucideIcons.x,
                      size: 20,
                      color: colors.onSurface.withValues(alpha: 0.6),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Obx(
                  () => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppSectionLabel(text: 'Joylashuv'.tr),
                      _buildRegionDropdown(),
                      const SizedBox(height: 12),
                      // Tumanlar yuklanayotganda maydon oʻrnida yumshoq
                      // almashuvchi yuklanish belgisi.
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child:
                            funcController.isLoadingDistricts.value
                                ? SizedBox(
                                  key: const ValueKey('loading'),
                                  height: AppDimensions.buttonHeight,
                                  child: Center(
                                    child: SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: colors.primary,
                                      ),
                                    ),
                                  ),
                                )
                                : KeyedSubtree(
                                  key: const ValueKey('districts'),
                                  child: _buildDistrictDropdown(),
                                ),
                      ),
                      const SizedBox(height: 26),
                      AppSectionLabel(
                        text: (_serviceSearchSelected ? 'Narx' : 'Maosh').tr,
                      ),
                      _buildPriceFields(theme),
                      const SizedBox(height: 26),
                      if (_serviceSearchSelected) ...[
                        AppSectionLabel(text: 'Tajriba (yil)'.tr),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final value in [0, 1, 3, 5, 10])
                              _ChoicePill(
                                label: value == 0 ? 'Barchasi'.tr : '$value+',
                                selected:
                                    funcController.serviceExperienceMin.value ==
                                    value,
                                onTap:
                                    () =>
                                        funcController
                                            .serviceExperienceMin
                                            .value = value,
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        AppSectionLabel(text: 'Saralash'.tr),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (value, label) in <(String, String)>[
                              ('newest', 'Eng yangi'),
                              ('completed', 'Ko‘p xizmat bajargan'),
                              ('rating', 'Yuqori reyting'),
                            ])
                              _ChoicePill(
                                label: label.tr,
                                selected:
                                    funcController.serviceSort.value == value,
                                onTap:
                                    () =>
                                        funcController.serviceSort.value =
                                            value,
                              ),
                          ],
                        ),
                      ] else ...[
                        AppSectionLabel(text: 'Ish va bandlik turi'.tr),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (value, label, isEmployment)
                                in _workTypes)
                              _ChoicePill(
                                label: label.tr,
                                selected:
                                    isEmployment
                                        ? funcController.employmentType.value ==
                                            value
                                        : funcController.jobType.value == value,
                                onTap: () {
                                  if (isEmployment) {
                                    final selected =
                                        funcController.employmentType.value ==
                                        value;
                                    funcController.jobType.value = null;
                                    funcController.employmentType.value =
                                        selected ? null : value;
                                  } else {
                                    final selected =
                                        funcController.jobType.value == value;
                                    funcController.employmentType.value = null;
                                    funcController.jobType.value =
                                        selected ? null : value;
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: _saveCurrentSearch,
                            icon: const Icon(
                              Icons.bookmark_add_outlined,
                              size: 18,
                            ),
                            label: Text('Qidiruvni saqlash'.tr),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) _showSavedSearches();
                              });
                            },
                            icon: const Icon(
                              Icons.bookmarks_outlined,
                              size: 18,
                            ),
                            label: Text('Saqlangan qidiruvlar'.tr),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Harakatlar paneli — varaq aylantirilganda ham joyida qoladi.
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: colors.onSurface.withValues(alpha: 0.07),
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  12 + media.viewPadding.bottom,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Tozalash'.tr,
                        onPressed: () {
                          funcController.clearFilters();
                          _reloadFromStart();
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Obx(
                        () => AppButton(
                          label: "Qo'llash".tr,
                          filled: true,
                          loading: _applyingFilters.value,
                          onPressed: () async {
                            if (_applyingFilters.value) return;
                            _applyingFilters.value = true;
                            try {
                              await _reloadFromStart();
                            } finally {
                              _applyingFilters.value = false;
                            }
                            if (!context.mounted) return;
                            Navigator.of(context).pop();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegionDropdown() {
    return _buildDropdown<int>(
      label: 'Viloyat'.tr,
      value: funcController.selectedRegion.value,
      items: [
        const DropdownMenuItem<int>(
          value: -1,
          child: Text('Butun O‘zbekiston'),
        ),
        ...funcController.regions
            .map(
              (region) => DropdownMenuItem<int>(
                value: region['id'] as int,
                child: Text(region['name'].toString(), maxLines: 1),
              ),
            )
            .toList(),
      ],
      onChanged: (value) async {
        if (value != null) {
          funcController.selectedRegion.value = value;
          funcController.districts.clear();
          funcController.selectedDistrict.value = null;
          if (value == -1) return;
          funcController.isLoadingDistricts.value = true;
          final districts = await apiController.fetchDistricts(value);
          funcController.districts.assignAll(districts);
          funcController.isLoadingDistricts.value = false;
        }
      },
      validator: (_) => null,
    );
  }

  Widget _buildDistrictDropdown() {
    if (funcController.selectedRegion.value == null ||
        funcController.selectedRegion.value == -1) {
      return const SizedBox.shrink();
    }
    return _buildDropdown<int>(
      label: 'Shahar/Tuman'.tr,
      value: funcController.selectedDistrict.value ?? -1,
      items: [
        const DropdownMenuItem<int>(
          value: -1,
          child: Text('Butun viloyat bo‘ylab'),
        ),
        ...funcController.districts
            .map(
              (district) => DropdownMenuItem<int>(
                value: district['id'] as int,
                child: Text(district['name'].toString(), maxLines: 1),
              ),
            )
            .toList(),
      ],
      onChanged: (value) {
        if (value != null) {
          funcController.selectedDistrict.value = value == -1 ? null : value;
        }
      },
      validator: (_) => null,
    );
  }

  /// "Narxdan" va "Narxgacha" — yonma-yon, bitta boʻlimda.
  Widget _buildPriceFields(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            initialValue:
                funcController.minPrice.value == null
                    ? null
                    : formatSalary(funcController.minPrice.value),
            keyboardType: TextInputType.number,
            inputFormatters: const [SalaryInputFormatter()],
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              labelText: 'Narxdan'.tr,
              suffixText: 'UZS',
            ),
            onChanged:
                (value) =>
                    funcController.minPrice.value =
                        value.isEmpty ? null : salaryDigits(value),
            validator: (value) {
              if (value != null && value.isNotEmpty) {
                final numValue = double.tryParse(salaryDigits(value));
                if (numValue == null || numValue < 0) {
                  return "Iltimos, to'g'ri narx kiriting".tr;
                }
              }
              return null;
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            initialValue:
                funcController.maxPrice.value == null
                    ? null
                    : formatSalary(funcController.maxPrice.value),
            keyboardType: TextInputType.number,
            inputFormatters: const [SalaryInputFormatter()],
            style: theme.textTheme.bodyMedium,
            decoration: InputDecoration(
              labelText: 'Narxgacha'.tr,
              suffixText: 'UZS',
            ),
            onChanged:
                (value) =>
                    funcController.maxPrice.value =
                        value.isEmpty ? null : salaryDigits(value),
            validator: (value) {
              if (value != null && value.isNotEmpty) {
                final numValue = double.tryParse(salaryDigits(value));
                if (numValue == null || numValue < 0) {
                  return "Iltimos, to'g'ri narx kiriting".tr;
                }
                final minPriceValue =
                    funcController.minPrice.value != null
                        ? double.tryParse(funcController.minPrice.value!)
                        : null;
                if (minPriceValue != null && numValue < minPriceValue) {
                  return "Narxgacha narxdan katta bo'lishi kerak".tr;
                }
              }
              return null;
            },
          ),
        ),
      ],
    );
  }

  /// Filtr oynasidagi tanlov maydoni.
  ///
  /// Toʻrtta dropdown avval bir xil 60 qatorlik bezak bilan takrorlangan
  /// edi; bezak endi mavzudan keladi.
  Widget _buildDropdown<T>({
    required String label,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
    String? Function(T?)? validator,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    // Regions can refresh while the sheet is open. A stale selected ID makes
    // DropdownButtonFormField throw and hides the entire filter content.
    final matchingItems = items.where((item) => item.value == value).length;
    final safeValue = matchingItems == 1 ? value : null;
    return DropdownButtonFormField2<T>(
      value: safeValue,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      dropdownStyleData: DropdownStyleData(
        maxHeight: 240,
        decoration: BoxDecoration(
          color: theme.cardTheme.color ?? colors.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        offset: const Offset(0, -6),
      ),
      iconStyleData: IconStyleData(
        icon: Icon(
          LucideIcons.chevronDown,
          size: 18,
          color: colors.onSurface.withValues(alpha: 0.5),
        ),
      ),
      style: theme.textTheme.bodyMedium,
      items: items,
      onChanged: onChanged,
      validator: validator,
      hint: Text(
        'Tanlang'.tr,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: colors.onSurface.withValues(alpha: 0.42),
        ),
      ),
    );
  }
}

/// Raqamni uchtalab guruhlaydi: 12345 → 12 345.
///
/// Uzilmas boʻshliq (U+00A0) — raqam ikki qatorga boʻlinib ketmaydi. Tor
/// boʻshliq (U+202F) ishlatilmadi: koʻp shriftlarda u yoʻq.
String _groupDigits(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer(value < 0 ? '-' : '');
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Qidiruv sahifasidagi kasb toifasi tugmasi.
class _CategoryShortcut extends StatelessWidget {
  const _CategoryShortcut({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 72,
      child: Material(
        color:
            selected
                ? colors.primary.withValues(alpha: .1)
                : colors.surfaceContainerHighest.withValues(alpha: .58),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: selected ? colors.primary : colors.onSurface,
                ),
                const SizedBox(height: 6),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.1,
                    color: colors.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeTypeCard extends StatelessWidget {
  const _HomeTypeCard({
    required this.label,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            height: 104,
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected ? accent : colors.outlineVariant,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              children: [
                Container(
                  width: 39,
                  height: 39,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, size: 22, color: accent),
                ),
                const SizedBox(height: 7),
                Expanded(
                  child: Center(
                    child: Text(
                      label.tr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.1,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Qidiruv yonidagi filtr tugmasi.
///
/// Filtr faol boʻlsa tugma urgʻu rangiga oʻtadi va burchagida faol
/// filtrlar soni chiqadi — avvalgi kichik nuqtadan aniqroq.
class _FilterButton extends StatefulWidget {
  const _FilterButton({required this.activeCount, required this.onTap});

  final int activeCount;
  final VoidCallback onTap;

  @override
  State<_FilterButton> createState() => _FilterButtonState();
}

class _FilterButtonState extends State<_FilterButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final input = theme.inputDecorationTheme;
    final active = widget.activeCount > 0;
    final radius = BorderRadius.circular(AppTheme.radiusControl);

    // Faol boʻlmaganda qidiruv maydoni bilan bir xil koʻrinadi.
    final idleFill = input.fillColor ?? colors.surfaceContainer;
    final idleBorder =
        input.enabledBorder?.borderSide.color ??
        colors.onSurface.withValues(alpha: 0.2);

    return Tooltip(
      message: 'Filtr'.tr,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          width: 54,
          decoration: BoxDecoration(
            color: active ? colors.primary : idleFill,
            borderRadius: radius,
            border: Border.all(
              color: active ? colors.primary : idleBorder,
              width: 1.2,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap,
              onTapDown: (_) => _setPressed(true),
              onTapUp: (_) => _setPressed(false),
              onTapCancel: () => _setPressed(false),
              borderRadius: radius,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end:
                          active
                              ? colors.onPrimary
                              : colors.onSurface.withValues(alpha: 0.75),
                    ),
                    duration: const Duration(milliseconds: 240),
                    builder:
                        (context, color, _) => Icon(
                          LucideIcons.slidersHorizontal,
                          size: 20,
                          color: color,
                        ),
                  ),
                  Positioned(
                    top: 7,
                    right: 7,
                    child: AnimatedScale(
                      scale: active ? 1 : 0,
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16),
                        height: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: colors.onPrimary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${widget.activeCount}',
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Katak / roʻyxat almashtirgichi.
///
/// Avval bitta tugma edi va ikonkasi *keyingi* holatni koʻrsatardi —
/// hozirgi koʻrinish qaysi ekani bilinmasdi. Endi ikkala variant ham
/// koʻrinadi, tanlangani ostida urgʻu foni sirpanib oʻtadi.
class _ViewToggle extends StatelessWidget {
  const _ViewToggle({required this.isGrid, required this.onChanged});

  final bool isGrid;
  final ValueChanged<bool> onChanged;

  static const double _segment = 40;
  static const double _height = 34;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(10));

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: colors.onSurface.withValues(alpha: 0.08)),
      ),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            left: isGrid ? 0 : _segment,
            top: 0,
            bottom: 0,
            width: _segment,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: radius,
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _segmentButton(
                context,
                icon: LucideIcons.layoutGrid,
                selected: isGrid,
                tooltip: 'Katak ko‘rinishi'.tr,
                onTap: () => onChanged(true),
              ),
              _segmentButton(
                context,
                icon: LucideIcons.list,
                selected: !isGrid,
                tooltip: 'Ro‘yxat ko‘rinishi'.tr,
                onTap: () => onChanged(false),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _segmentButton(
    BuildContext context, {
    required IconData icon,
    required bool selected,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: selected ? null : onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: _segment,
            height: _height,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                end:
                    selected
                        ? colors.onPrimary
                        : colors.onSurface.withValues(alpha: 0.55),
              ),
              duration: const Duration(milliseconds: 220),
              builder:
                  (context, color, _) => Icon(icon, size: 17, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filtr varagʻidagi tanlov tugmasi.
class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(12);
    final foreground =
        selected ? colors.onPrimary : colors.onSurface.withValues(alpha: 0.8);

    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color:
              selected
                  ? colors.primary
                  : colors.onSurface.withValues(alpha: 0.04),
          borderRadius: radius,
          border: Border.all(
            color:
                selected
                    ? colors.primary
                    : colors.onSurface.withValues(alpha: 0.12),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Belgi faqat tanlanganda chiqadi va matnni yumshoq suradi.
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child:
                        selected
                            ? Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Icon(
                                LucideIcons.check,
                                size: 15,
                                color: foreground,
                              ),
                            )
                            : const SizedBox.shrink(),
                  ),
                  // `AnimatedDefaultTextStyle` uslubni toʻliq almashtiradi,
                  // shuning uchun asos mavzudan olinadi — aks holda shrift
                  // oilasi yoʻqolardi.
                  Flexible(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      style: (theme.textTheme.labelLarge ?? const TextStyle())
                          .copyWith(
                            fontSize: 13.5,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                            color: foreground,
                          ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
