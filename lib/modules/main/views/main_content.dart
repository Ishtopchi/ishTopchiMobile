import '../../../core/utils/home_search.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../widgets/home_spotlight.dart';
import 'worker_search_screen.dart';
import 'job_matches.dart';
import 'dart:async';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:ishtopchi/modules/main/views/skeleton_post_card.dart';
import 'package:ishtopchi/modules/main/views/map_posts_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pull_to_refresh_flutter3/pull_to_refresh_flutter3.dart';

import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/post_card.dart';
import '../../../common/widgets/premium_components.dart';
import '../../../common/widgets/refresh_component.dart';
import '../../../config/theme/app_dimensions.dart';
import '../../../config/theme/app_theme.dart';
import '../../../config/theme/app_colors.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/utils/breakpoints.dart';
import '../../../core/utils/salary_format.dart';
import '../../ai/views/ai_assistant_screen.dart';
import '../../ad_posting/controllers/ad_posting_controller.dart';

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
  final _priceRevision = 0.obs;
  bool _results = false;
  bool _serviceSearchSelected = false;
  final RxnString _specialtyQuery = RxnString();

  String _effectiveSearch(String search) => [
    search.trim(),
    _specialtyQuery.value?.trim() ?? '',
  ].where((part) => part.isNotEmpty).join(' ');

  void _setFilterCategories(List<Map<String, dynamic>> categories) {
    if (!mounted) return;
    funcController.categories.assignAll(categories);
    final specialty = _specialtyQuery.value;
    if (specialty == null) return;
    for (final category in categories) {
      if ('${category['title'] ?? ''}'.trim().toLowerCase() ==
          specialty.toLowerCase()) {
        funcController.selectedCategory.value = category['id'] as int?;
        _specialtyQuery.value = null;
        break;
      }
    }
  }

  Map<int, String> get _extraFilterSpecialties {
    final type = funcController.mainFeedFilter.value;
    final names =
        type == 'SERVICE'
            ? AdPostingController.serviceSpecialties
            : type == 'REMOTE'
            ? AdPostingController.remoteSpecialties
            : type == 'DAILY'
            ? AdPostingController.dailySpecialties
            : [
              ...AdPostingController.additionalSpecialties,
              if (type == 'ALL') ...AdPostingController.serviceSpecialties,
            ];
    final existing =
        funcController.categories
            .map(
              (category) => '${category['title'] ?? ''}'.trim().toLowerCase(),
            )
            .toSet();
    final result = <int, String>{};
    for (final name in names) {
      if (name == 'Boshqa' || !existing.add(name.toLowerCase())) continue;
      result[-1000 - result.length] = name;
    }
    return result;
  }

  late final Worker _serviceListingsSync = ever<int>(
    funcController.serviceListingsRevision,
    (_) {
      if (mounted && _searchPostType == 'SERVICE') _reloadFromStart();
    },
  );

  String? get _searchPostType {
    if (funcController.mainFeedFilter.value == 'SERVICE') return 'SERVICE';
    if (funcController.mainFeedFilter.value == 'JOB' ||
        funcController.jobType.value != null ||
        funcController.employmentType.value != null) {
      return 'JOB';
    }
    // Asosiy qidiruv barcha eʼlonlarni qamrab oladi. "ish" va "xizmat"
    // kabi so‘zlardan turini server aniqlaydi.
    return null;
  }

  void _selectMainFeedFilter(String value, {bool reload = true}) {
    final next = funcController.mainFeedFilter.value == value ? 'ALL' : value;
    setState(() {
      funcController.mainFeedFilter.value = next;
      _serviceSearchSelected = next == 'SERVICE';
      funcController.serviceSearchMode.value = _serviceSearchSelected;
      funcController.jobType.value =
          const {'FULL_TIME', 'DAILY', 'REMOTE'}.contains(next) ? next : null;
      funcController.employmentType.value = null;
      funcController.selectedCategory.value = null;
      _specialtyQuery.value = null;
      if (next != 'SERVICE') {
        funcController.serviceAvailability.value = null;
        funcController.serviceExperienceMin.value = 0;
        funcController.serviceSort.value = 'newest';
      }
    });
    apiController
        .fetchCategories(
          categoryType:
              next == 'SERVICE'
                  ? 'SERVICE'
                  : next == 'ALL'
                  ? null
                  : 'JOB',
        )
        .then((items) {
          if (funcController.mainFeedFilter.value == next) {
            _setFilterCategories(items);
          }
        });
    if (reload) _reloadFromStart();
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
    _searchSync;
    _serviceSearchSelected = funcController.mainFeedFilter.value == 'SERVICE';
    if (widget.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
      if (funcController.categories.isEmpty) {
        apiController
            .fetchCategories(
              categoryType:
                  funcController.mainFeedFilter.value == 'SERVICE'
                      ? 'SERVICE'
                      : funcController.mainFeedFilter.value == 'ALL'
                      ? null
                      : 'JOB',
            )
            .then(_setFilterCategories);
      }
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
      search: _effectiveSearch(funcController.searchQuery.value),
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
        search: _effectiveSearch(funcController.searchQuery.value),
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
      search: _effectiveSearch(funcController.searchQuery.value),
      postType: _searchPostType,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keng ekranda lenta chetdan chetga choʻzilmaydi — kartalar
    // oʻqiladigan ustunda qoladi. Telefonda hech narsa oʻzgarmaydi.
    final serviceUnavailable =
        _serviceSearchSelected && !ApiController.serviceApiEnabled;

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
                        _selectMainFeedFilter('ALL');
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
                        final loadFailed = funcController.postsLoadFailed.value;
                        return SliverToBoxAdapter(
                          child: AppEmptyState(
                            icon:
                                loadFailed
                                    ? LucideIcons.wifiOff
                                    : LucideIcons.fileText,
                            title:
                                loadFailed
                                    ? 'E’lonlarni yuklab bo‘lmadi'
                                    : 'Postlar mavjud emas'.tr,
                            message:
                                loadFailed
                                    ? 'Internet aloqasini tekshirib, qayta urinib ko‘ring.'
                                    : 'Postlar topilmadi tavsifi'.tr,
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
        if (_results)
          ListTile(
            leading: IconButton(
              onPressed: () => setState(() => _results = false),
              icon: const Icon(Icons.arrow_back),
            ),
            title: Text("Qidiruv natijalari".tr),
          ),

        // Ilgari joylashuv, eʼlonlar soni, filtr va koʻrinish tugmasi
        // bitta qatorga tiqilgan edi — tuman nomi uzun boʻlsa, qolganlari
        // siqilib qolardi. Endi har birining oʻz joyi bor: qidiruv va
        // filtr bir qatorda, natija va koʻrinish ikkinchisida.
        if (widget.focusSearch || _results)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: AppReveal(child: _buildSearchRow(context)),
          )
        else ...[
          HomeSpotlight(
            map:
                () => Get.to(
                  () => MapPostsScreen(
                    initialType: switch (funcController.mainFeedFilter.value) {
                      'SERVICE' => 2,
                      'DAILY' => 3,
                      'REMOTE' => 4,
                      'JOB' || 'FULL_TIME' => 1,
                      _ => 0,
                    },
                    search: _effectiveSearch(funcController.searchQuery.value),
                    postType: _searchPostType,
                  ),
                ),
            ai: () => Get.to(() => const AiAssistantScreen()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: AppReveal(child: _buildSearchRow(context)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Obx(() => _buildHomeCategoryTiles(context)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final stacked =
                    constraints.maxWidth < 370 ||
                    MediaQuery.textScalerOf(context).scale(14) > 16;
                final width =
                    stacked
                        ? constraints.maxWidth
                        : (constraints.maxWidth - 8) / 2;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width: width,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                        ),
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          if (ModalRoute.of(context)?.isCurrent == true)
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const JobMatches(),
                              ),
                            );
                        },
                        icon: const Icon(Icons.work_outline),
                        label: const Text('Menga mos ishlar'),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          FocusScope.of(context).unfocus();
                          if (ModalRoute.of(context)?.isCurrent != true) return;
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => WorkerSearchScreen(
                                    load: apiController.searchWorkers,
                                    loadReady:
                                        (q, p) => apiController.searchWorkers(
                                          q,
                                          p,
                                          ready: true,
                                        ),
                                  ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.person_search_outlined),
                        label: const Text('Ishchi qidirish'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
        Obx(() => _activeSelections()),
        if (_results || widget.focusSearch)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Obx(() => _types(false)),
          ),
        if (widget.focusSearch) ...[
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
    const categories = <(String, String, String, IconData, Color)>[
      (
        'FULL_TIME',
        'Doimiy ish',
        'Doimiy ish o‘rinlari',
        LucideIcons.briefcaseBusiness,
        Color(0xFF284D88),
      ),
      (
        'SERVICE',
        'Xizmatlar',
        'Ustalar va xizmatlar',
        LucideIcons.wrench,
        Color(0xFF188E83),
      ),
      (
        'DAILY',
        'Kunlik ishlar',
        'Qisqa muddatli ish',
        LucideIcons.calendarDays,
        Color(0xFFD49326),
      ),
      (
        'REMOTE',
        'Masofaviy ish',
        'Frilanserlik ishlar',
        LucideIcons.laptop,
        Color(0xFF7454B0),
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(
              child: _HomeTypeCard(
                label: categories[i].$2,
                subtitle: categories[i].$3,
                icon: categories[i].$4,
                accent: categories[i].$5,
                selected: selected == categories[i].$1,
                onTap: () => _selectMainFeedFilter(categories[i].$1),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHomeFeedHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: .55);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Icon(
          Icons.local_fire_department_rounded,
          color: Color(0xffff6227),
          size: 23,
        ),
        const SizedBox(width: 5),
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
                    _ => 'Yangi e’lonlar'.tr,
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
        if (!_results)
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child: Obx(
                () =>
                    funcController.mainFeedFilter.value == 'ALL'
                        ? TextButton(
                          onPressed: () => setState(() => _results = true),
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          child:
                              MediaQuery.sizeOf(context).width < 360 ||
                                      MediaQuery.textScalerOf(
                                            context,
                                          ).scale(11) >
                                          13
                                  ? Tooltip(
                                    message: "Barchasini ko‘rish".tr,
                                    child: const Icon(
                                      Icons.arrow_forward_rounded,
                                    ),
                                  )
                                  : Text(
                                    'Barchasini ko‘rish →'.tr,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                        )
                        : IconButton(
                          tooltip: 'Barcha e’lonlar',
                          onPressed: () => _selectMainFeedFilter('ALL'),
                          icon: const Icon(LucideIcons.rotateCcw, size: 18),
                        ),
              ),
            ),
          ),
        const SizedBox(width: 5),
        Obx(
          () => _ViewToggle(
            isGrid: funcController.isGridView.value,
            onChanged: (grid) => funcController.isGridView.value = grid,
          ),
        ),
      ],
    );
  }

  Widget _types(bool sheet) {
    final current = funcController.mainFeedFilter.value;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (key, label) in [
            ('ALL', 'Hammasi'),
            ('JOB', 'Ish e’lonlari'),
            ('SERVICE', 'Xizmatlar'),
            if (sheet) ...[('DAILY', 'Kunlik ishlar'), ('REMOTE', 'Masofaviy')],
          ])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _ChoicePill(
                label: label.tr,
                selected:
                    key == current ||
                    (!sheet &&
                        key == 'JOB' &&
                        !{'ALL', 'SERVICE'}.contains(current)),
                onTap: () => _selectMainFeedFilter(key, reload: !sheet),
              ),
            ),
        ],
      ),
    );
  }

  String _areaName() {
    final c = funcController;
    final id = c.selectedDistrict.value ?? c.selectedRegion.value;
    if (id == -1) return 'Butun O‘zbekiston';
    return (c.selectedDistrict.value == null ? c.regions : c.districts)
            .firstWhereOrNull((item) => item['id'] == id)?['name']
            ?.toString() ??
        'Hudud';
  }

  Widget _activeSelections({bool sheet = false}) {
    final c = funcController;
    final suggestion = homeSearchProposal(c.searchQuery.value, [
      for (final place in [...c.regions, ...c.districts])
        place['name'].toString(),
    ]);
    final ambiguous =
        RegExp(r'\bish\b').hasMatch(c.searchQuery.value.toLowerCase()) &&
        RegExp(r'\bxizmat\b').hasMatch(c.searchQuery.value.toLowerCase()) &&
        c.mainFeedFilter.value == 'ALL';
    Widget chip(String label, VoidCallback remove) => InputChip(
      label: Text(label),
      onDeleted: () {
        remove();
        if (!sheet) _reloadFromStart();
      },
    );
    final work = c.jobType.value ?? c.employmentType.value;
    final items = <Widget>[
      for (final a in c.extraAreas) chip(a.name, () => c.extraAreas.remove(a)),
      if (!sheet) ...[
        if (c.selectedRegion.value != null || c.selectedDistrict.value != null)
          chip(_areaName(), () {
            c.selectedRegion.value = null;
            c.selectedDistrict.value = null;
          }),
        if (c.selectedCategory.value != null || _specialtyQuery.value != null)
          chip(
            _specialtyQuery.value ??
                c.categories
                    .firstWhereOrNull(
                      (item) => item['id'] == c.selectedCategory.value,
                    )?['title']
                    ?.toString() ??
                'Kategoriya',
            () {
              c.selectedCategory.value = null;
              _specialtyQuery.value = null;
            },
          ),
        if (work != null)
          chip(
            _workTypes.firstWhereOrNull((e) => e.$1 == work)?.$2 ?? work,
            () {
              c.jobType.value = null;
              c.employmentType.value = null;
              if ({
                'DAILY',
                'REMOTE',
                'FULL_TIME',
              }.contains(c.mainFeedFilter.value)) {
                c.mainFeedFilter.value = 'ALL';
              }
            },
          ),
        if (c.serviceExperienceMin.value > 0)
          chip(
            '${c.serviceExperienceMin.value}+ yil',
            () => c.serviceExperienceMin.value = 0,
          ),
        if (c.minPrice.value != null || c.maxPrice.value != null)
          chip(
            '${formatSalary(c.minPrice.value ?? "0")} – ${c.maxPrice.value == null ? "∞" : formatSalary(c.maxPrice.value)} so‘m',
            () {
              c.minPrice.value = null;
              c.maxPrice.value = null;
            },
          ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!sheet && ambiguous)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                const Text('Ish qidiryapsizmi yoki xizmat?'),
                if (!_results && !widget.focusSearch) _types(false),
              ],
            ),
          ),
        if (!sheet && suggestion != null)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.auto_awesome, color: Colors.deepPurple),
              title: Text('“$suggestion” demoqchimisiz?'),
              trailing: const Icon(Icons.arrow_forward),
              onTap: () {
                _searchController.text = suggestion;
                _onSearchChanged(suggestion);
                setState(() => _results = true);
              },
            ),
          ),
        if (items.isNotEmpty)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: sheet ? 0 : 16),
            child: Row(
              children: [
                for (final w in items)
                  Padding(padding: const EdgeInsets.only(right: 6), child: w),
              ],
            ),
          ),
      ],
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
      search: _effectiveSearch(value),
      page: 1,
      postType: _searchPostType,
    );
    refreshController.refreshCompleted();
  }

  /// Faol filtrlar soni — filtr tugmasidagi belgi uchun.
  int get _activeFilterCount =>
      funcController.extraAreas.length +
      (['JOB', 'SERVICE'].contains(funcController.mainFeedFilter.value)
          ? 1
          : 0) +
      [
        funcController.selectedRegion.value,
        funcController.selectedDistrict.value,
        funcController.selectedCategory.value,
        _specialtyQuery.value,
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
                hintText: 'Ish va xizmat qidirish'.tr,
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
              onSubmitted: (v) {
                _searchDebounce?.cancel();
                setState(() => _results = true);
                _loadSearchResults(v);
              },
            ),
          ),
          const SizedBox(width: 10),
          Obx(
            () => _FilterButton(
              activeCount: _activeFilterCount,
              onTap: () => _showFilterDialog(this.context),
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
        if (funcController.selectedRegion.value == selectedRegion) {
          funcController.districts.assignAll(districts);
        }
      });
    }
    if (funcController.categories.isEmpty) {
      apiController
          .fetchCategories(
            categoryType:
                _serviceSearchSelected
                    ? 'SERVICE'
                    : funcController.mainFeedFilter.value == 'ALL'
                    ? null
                    : 'JOB',
          )
          .then(_setFilterCategories);
    }

    // Markazdagi oyna oʻrniga pastdan chiqadigan varaq: bosh barmoq
    // yetadigan joyda, roʻyxat uzun boʻlsa ham tugmalar koʻrinib turadi.
    final c = funcController;
    final previous = (c.minPrice.value, c.maxPrice.value);
    int fingerprint() => Object.hashAll([
      c.selectedRegion.value,
      c.selectedDistrict.value,
      ...c.extraAreas,
      c.selectedCategory.value,
      _specialtyQuery.value,
      c.jobType.value,
      c.employmentType.value,
      c.minPrice.value,
      c.maxPrice.value,
      c.mainFeedFilter.value,
      c.serviceExperienceMin.value,
      c.serviceSort.value,
    ]);
    final before = fingerprint();
    showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _buildFilterSheet(context),
    ).then((applied) {
      if (!mounted || applied == true || _applyingFilters.value) return;
      if ((double.tryParse(c.minPrice.value ?? '') ?? 0) >
          (double.tryParse(c.maxPrice.value ?? '') ?? double.infinity)) {
        c.minPrice.value = previous.$1;
        c.maxPrice.value = previous.$2;
      }
      if (before != fingerprint()) {
        _reloadFromStart();
      }
    });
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
                  Icon(LucideIcons.slidersHorizontal, color: colors.primary),
                  const SizedBox(width: 10),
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
                      _types(true), const SizedBox(height: 10),
                      AppSectionLabel(text: 'Joylashuv'.tr),
                      _activeSelections(sheet: true),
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
                      const SizedBox(height: 12),
                      if ((funcController.selectedRegion.value ?? 0) > 0)
                        TextButton.icon(
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: const Text('Yana hudud qo‘shish'),
                          onPressed: () {
                            final c = funcController;
                            final area = (
                              region: c.selectedRegion.value!,
                              district: c.selectedDistrict.value,
                              name: _areaName(),
                            );
                            if (!c.extraAreas.contains(area)) {
                              c.extraAreas.add(area);
                            }
                            c.selectedRegion.value = null;
                            c.selectedDistrict.value = null;
                            c.districts.clear();
                          },
                        ),
                      Builder(
                        builder: (context) {
                          final extras = _extraFilterSpecialties;
                          final specialtyId =
                              extras.entries
                                  .where(
                                    (entry) =>
                                        entry.value == _specialtyQuery.value,
                                  )
                                  .firstOrNull
                                  ?.key;
                          return _buildDropdown<int>(
                            label: 'Kategoriya',
                            value:
                                funcController.selectedCategory.value ??
                                specialtyId,
                            items: [
                              const DropdownMenuItem<int>(
                                value: -1,
                                child: Text('Barcha kategoriyalar'),
                              ),
                              ...funcController.categories.map(
                                (category) => DropdownMenuItem<int>(
                                  value: category['id'] as int,
                                  child: Text(
                                    '${category['title']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              ...extras.entries.map(
                                (entry) => DropdownMenuItem<int>(
                                  value: entry.key,
                                  child: Text(
                                    entry.value,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              _specialtyQuery.value = extras[value];
                              funcController.selectedCategory.value =
                                  value != null && value > 0 ? value : null;
                            },
                          );
                        },
                      ),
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
                        AppSectionLabel(text: 'Ish turi va jadvali'.tr),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (value, label, isSchedule) in _workTypes)
                              _ChoicePill(
                                label: label.tr,
                                selected:
                                    isSchedule
                                        ? funcController.employmentType.value ==
                                            value
                                        : funcController.jobType.value == value,
                                onTap: () {
                                  final selected =
                                      isSchedule
                                          ? funcController
                                                  .employmentType
                                                  .value ==
                                              value
                                          : funcController.jobType.value ==
                                              value;
                                  if ({'REMOTE', 'DAILY', 'FULL_TIME'}.contains(
                                    funcController.mainFeedFilter.value,
                                  )) {
                                    funcController.mainFeedFilter.value = 'ALL';
                                  }
                                  funcController.jobType.value = null;
                                  funcController.employmentType.value = null;
                                  if (!selected) {
                                    if (isSchedule) {
                                      funcController.employmentType.value =
                                          value;
                                    } else {
                                      funcController.jobType.value = value;
                                    }
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      AppSectionLabel(
                        text: (_serviceSearchSelected ? 'Narx' : 'Maosh').tr,
                      ),
                      KeyedSubtree(
                        key: ValueKey(_priceRevision.value),
                        child: _buildPriceFields(theme),
                      ),
                      Obx(() {
                        final low =
                            double.tryParse(
                              funcController.minPrice.value ?? '',
                            ) ??
                            0;
                        final high =
                            double.tryParse(
                              funcController.maxPrice.value ?? '',
                            ) ??
                            (low > 30000000 ? low : 30000000);
                        final top = [
                          30000000.0,
                          low,
                          high,
                        ].reduce((a, b) => a > b ? a : b);
                        if (low > high) {
                          return const Text(
                            'Eng kam summa eng yuqori summadan katta.',
                            style: TextStyle(color: Colors.red),
                          );
                        }
                        return RangeSlider(
                          max: top,
                          divisions: 300,
                          values: RangeValues(low, high),
                          onChanged: (v) {
                            funcController.minPrice.value =
                                v.start == 0
                                    ? null
                                    : v.start.round().toString();
                            funcController.maxPrice.value =
                                v.end.round().toString();
                            _priceRevision.value++;
                          },
                        );
                      }),
                      const SizedBox(height: 26),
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
                      flex: 2,
                      child: PremiumButton(
                        label: 'Tozalash'.tr,
                        kind: PremiumButtonKind.secondary,
                        singleLine: true,
                        onPressed: () {
                          funcController.clearFilters();
                          setState(() => _serviceSearchSelected = false);
                          _specialtyQuery.value = null;
                          _reloadFromStart();
                          Navigator.of(context).pop(true);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Obx(
                        () => PremiumButton(
                          label: "Qo'llash".tr,
                          icon: LucideIcons.check,
                          loading: _applyingFilters.value,
                          onPressed: () async {
                            if (_applyingFilters.value) return;
                            if ((double.tryParse(
                                      funcController.minPrice.value ?? '',
                                    ) ??
                                    0) >
                                (double.tryParse(
                                      funcController.maxPrice.value ?? '',
                                    ) ??
                                    double.infinity)) {
                              return;
                            }
                            _applyingFilters.value = true;
                            try {
                              await _reloadFromStart();
                            } finally {
                              _applyingFilters.value = false;
                            }
                            if (!context.mounted) return;
                            Navigator.of(context).pop(true);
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
        ...funcController.regions.map(
          (region) => DropdownMenuItem<int>(
            value: region['id'] as int,
            child: Text(region['name'].toString(), maxLines: 1),
          ),
        ),
      ],
      onChanged: (value) async {
        if (value != null) {
          funcController.selectedRegion.value = value;
          funcController.districts.clear();
          funcController.selectedDistrict.value = null;
          if (value == -1) {
            funcController.extraAreas.clear();
            funcController.isLoadingDistricts.value = false;
            return;
          }
          funcController.isLoadingDistricts.value = true;
          final districts = await apiController.fetchDistricts(value);
          if (funcController.selectedRegion.value != value) return;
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
        ...funcController.districts.map(
          (district) => DropdownMenuItem<int>(
            value: district['id'] as int,
            child: Text(district['name'].toString(), maxLines: 1),
          ),
        ),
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
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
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
        color: colors.surfaceContainer,
        elevation: 0,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: .065),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: .025),
                  accent.withValues(alpha: selected ? .33 : .15),
                ],
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                color: selected ? accent : accent.withValues(alpha: .14),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/${icon == LucideIcons.wrench
                      ? 'home_service'
                      : icon == LucideIcons.calendarDays
                      ? 'home_daily'
                      : icon == LucideIcons.laptop
                      ? 'home_remote'
                      : 'post_job'}.svg',
                  height: 36,
                  width: 54,
                ),
                const SizedBox(height: 5),
                Text(
                  label.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle.tr,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.12,
                    color: colors.onSurface.withValues(alpha: .56),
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
            color: active ? colors.primary : AppColors.primaryNavy,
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
                      end: active ? colors.onPrimary : Colors.white,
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
