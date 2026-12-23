import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'account_stats.dart';
import 'account_ui.dart';
import '../../../common/widgets/post_card.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';

/// Foydalanuvchining oʻz eʼlonlari.
class MyPostsScreen extends StatefulWidget {
  const MyPostsScreen({super.key});

  @override
  MyPostsScreenState createState() => MyPostsScreenState();
}

class MyPostsScreenState extends State<MyPostsScreen> {
  final funcController = Get.find<FuncController>();
  final apiController = Get.find<ApiController>();
  String filter = 'Barchasi', query = '';
  bool loading = true, failed = false, grid = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final items = await apiController.accountPosts();
      if (!mounted) return;
      funcController.mePosts.assignAll(
        items.where((e) => e.postType != 'SERVICE'),
      );
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => AccountPage(
    title: 'Mening e’lonlarim'.tr,
    actions: [
      IconButton(
        tooltip: 'E’lon qo‘shish'.tr,
        icon: const Icon(Icons.add),
        onPressed: () {
          Navigator.of(context).pop();
          funcController.setBarIndex(2);
        },
      ),
    ],
    child: Obx(() {
      final all = funcController.mePosts.toList();
      if (loading) return const Center(child: CircularProgressIndicator());
      if (failed) {
        return Center(
          child: TextButton(onPressed: load, child: Text('Qayta urinish'.tr)),
        );
      }
      final posts =
          all
              .where(
                (p) =>
                    (filter == 'Barchasi' || accountStatus(p) == filter) &&
                    [p.title, p.content]
                        .whereType<String>()
                        .join(' ')
                        .toLowerCase()
                        .contains(query),
              )
              .toList();
      final active = all.where((p) => accountStatus(p) == 'Faol').length;
      return RefreshIndicator(
        onRefresh: load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged:
                                (value) => setState(
                                  () => query = value.toLowerCase().trim(),
                                ),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: 'Qidiruv'.tr,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => setState(() => grid = !grid),
                          icon: Icon(grid ? Icons.list : Icons.grid_view),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final key in [
                          'Barchasi',
                          'Faol',
                          'Tekshiruvda',
                          'Yakunlangan',
                          'Rad etilgan',
                          if (all.any((p) => accountStatus(p) == 'Arxiv'))
                            'Arxiv',
                        ])
                          ChoiceChip(
                            showCheckmark: false,
                            label: Text(
                              '${key.tr} (${key == "Barchasi" ? all.length : all.where((p) => accountStatus(p) == key).length})',
                            ),
                            selected: key == filter,
                            onSelected: (_) => setState(() => filter = key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AccountPanel([
                      ListTile(
                        leading: const Icon(
                          Icons.campaign_outlined,
                          color: accountBlue,
                        ),
                        title: Text(
                          '${"Faol e’lonlar".tr} · $active / ${ApiController.maxActiveJobs}',
                        ),
                        subtitle: Text(
                          'Bir vaqtda 3 ta faol ish e’loni bo‘lishi mumkin.'.tr,
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ),
            if (posts.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      (all.isEmpty
                              ? 'Hozircha e’lonlaringiz yo‘q'
                              : 'Mos natija topilmadi')
                          .tr,
                    ),
                  ),
                ),
              )
            else
              _buildList(
                context,
                itemCount: posts.length,
                builder:
                    (context, index) =>
                        PostCard(post: posts[index], mePost: true),
              ),
          ],
        ),
      );
    }),
  );
  Widget _buildList(
    BuildContext context, {
    required int itemCount,
    required Widget Function(BuildContext, int) builder,
  }) {
    // Yuklash paneli oʻchirilgan boʻlsa, oxirgi karta suzuvchi pastki
    // panel ostida qolmasligi uchun uning balandligicha boʻshliq.
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final padding = EdgeInsets.fromLTRB(8, 0, 8, 16 + bottomInset);

    final sliver =
        grid
            ? SliverGrid(
              gridDelegate: PostCard.gridDelegate(context, mePost: true),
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
}
