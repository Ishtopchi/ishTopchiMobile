import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/api_controller.dart';
import '../../../core/models/me_post_model.dart';
import 'account_ui.dart';

String accountStatus(MeData item) {
  if (item.status == 'ARCHIVED') return 'Arxiv';
  if (item.status == 'REJECTED') return 'Rad etilgan';
  if (item.status == 'PENDING') return 'Tekshiruvda';
  if (item.isOpen == false) return 'Yakunlangan';
  if (item.status == 'APPROVED' && item.isOpen == true) return 'Faol';
  return 'Boshqa';
}

class AccountStats extends StatefulWidget {
  const AccountStats({super.key});
  @override
  State<AccountStats> createState() => _AccountStatsState();
}

class _AccountStatsState extends State<AccountStats> {
  final api = Get.find<ApiController>();
  late Future<List<MeData>> request = api.accountPosts();
  int tab = 0;
  @override
  Widget build(BuildContext context) => AccountPage(
    title: 'Statistika'.tr,
    actions: [
      IconButton(
        onPressed: () => setState(() => request = api.accountPosts()),
        icon: const Icon(Icons.refresh),
      ),
    ],
    child: FutureBuilder<List<MeData>>(
      future: request,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => request = api.accountPosts()),
              child: Text('Qayta urinish'.tr),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final posts =
            snapshot.data!
                .where(
                  (e) => tab == 0 || (e.postType == 'SERVICE') == (tab == 2),
                )
                .toList()
              ..sort((a, b) => (b.views ?? -1).compareTo(a.views ?? -1));
        final views =
            posts.every((p) => p.views != null)
                ? posts.fold<int>(0, (n, p) => n + p.views!).toString()
                : '—';
        return ListView(
          children: [
            AccountHero(
              Icons.insights,
              'Faoliyat ko‘rsatkichlari'.tr,
              'Barcha vaqt'.tr,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final t
                      in ['Umumiy', 'E’lonlar', 'Xizmatlar'].asMap().entries)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(t.value.tr),
                      selected: tab == t.key,
                      onSelected: (_) => setState(() => tab = t.key),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: AccountPanel([
                ListTile(
                  leading: const Icon(
                    Icons.layers_outlined,
                    color: accountBlue,
                  ),
                  title: Text('Jami'.tr),
                  trailing: Text(
                    '${posts.length}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.visibility_outlined,
                    color: Colors.teal,
                  ),
                  title: Text('Ko‘rishlar'.tr),
                  trailing: Text(
                    views,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ]),
            ),
            if (posts.isEmpty) Center(child: Text('Ma’lumot yo‘q'.tr)),
            for (final post in posts)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: AccountPanel([
                  ListTile(
                    leading: Icon(
                      post.postType == 'SERVICE'
                          ? Icons.build_outlined
                          : Icons.work_outline,
                    ),
                    title: Text(post.title ?? '—'),
                    subtitle: Text(accountStatus(post).tr),
                    trailing: Text('${post.views ?? "—"}'),
                  ),
                ]),
              ),
          ],
        );
      },
    ),
  );
}
