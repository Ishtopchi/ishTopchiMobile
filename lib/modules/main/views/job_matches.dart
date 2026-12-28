import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/api_controller.dart';
import '../../../core/models/post_model.dart' show Data;
import 'post_detail_screen.dart';
import '../../ai/views/ai_assistant_screen.dart';

String amount(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => ' ',
);

String salarySummary(List<Data> jobs) {
  final values =
      jobs
          .map((p) => num.tryParse(p.salaryFrom ?? ''))
          .whereType<num>()
          .where((v) => v > 0)
          .toList()
        ..sort();
  if (values.length < 3) return '';
  final mid = values.length ~/ 2;
  final median =
      values.length.isOdd ? values[mid] : (values[mid] + values[mid - 1]) / 2;
  return '${values.length} ta e’londagi boshlang‘ich maosh medianasi: ${amount(median)} so‘m';
}

bool startsToday(Data p, DateTime now) {
  final day = now.toUtc().add(const Duration(hours: 5));
  final date =
      '${day.day.toString().padLeft(2, "0")}.${day.month.toString().padLeft(2, "0")}.${day.year}';
  return p.jobType == 'DAILY' &&
      (p.content ?? '')
          .split('\n')
          .any((s) => s.trim() == 'Boshlanish sanasi: $date');
}

class JobMatches extends StatefulWidget {
  const JobMatches({super.key});
  @override
  State<JobMatches> createState() => _JobMatchesState();
}

class _JobMatchesState extends State<JobMatches> {
  final api = Get.find<ApiController>();
  final input = TextEditingController();
  late final me = api.funcController.userMe.value.data;
  late final district = me?.district;
  bool local = false,
      today = false,
      daily = false,
      loading = true,
      failed = false,
      saving = false,
      alertError = false;
  List<Data> jobs = [];
  List<Map> alerts = [];
  List<String> titles = [];
  String applied = '';
  int generation = 0;
  @override
  void initState() {
    super.initState();
    local = district?.id != null;
    refresh();
    if (me?.id != null) {
      readAlerts();
      readTitles();
    }
  }

  Future<void> readTitles() async {
    try {
      final data = await api.career('resumes?user_id=${me!.id}&limit=5');
      if (mounted)
        setState(
          () =>
              titles =
                  (data as List)
                      .where((r) => r['user']?['id'] == me!.id)
                      .map((r) => r['title']?.toString().trim() ?? '')
                      .where((s) => s.isNotEmpty)
                      .toSet()
                      .toList(),
        );
    } catch (_) {
      /* Manual search remains available. */
    }
  }

  Future<void> readAlerts() async {
    try {
      final result = await api.career('posts/saved-searches');
      if (mounted)
        setState(() {
          alerts =
              (result as List)
                  .whereType<Map>()
                  .where((s) => s['post_type'] == 'JOB' && s['notify'] == true)
                  .toList();
          alertError = false;
        });
    } catch (_) {
      if (mounted) setState(() => alertError = true);
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final seq = ++generation;
    setState(() {
      applied = input.text.trim();
      loading = true;
      failed = false;
    });
    try {
      final rows = await api.matchingJobs(
        keyword: applied,
        daily: daily,
        district: local ? district?.id : null,
      );
      if (mounted && generation == seq)
        setState(
          () =>
              jobs =
                  today
                      ? rows
                          .where((p) => startsToday(p, DateTime.now()))
                          .toList()
                      : rows,
        );
    } catch (_) {
      if (mounted && generation == seq) setState(() => failed = true);
    } finally {
      if (mounted && generation == seq) setState(() => loading = false);
    }
  }

  Future<void> toggle([Map? old]) async {
    if (saving) return;
    final yes = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(
              old == null
                  ? 'Bildirishnomani yoqish'
                  : 'Bildirishnomani o‘chirish',
            ),
            content: Text(
              old == null
                  ? '“$applied” so‘zi qatnashgan yangi ishlar uchun xabar olasiz. Hudud: ${local ? district?.name : 'Barcha hududlar'}.'
                  : '“${old['query']}” bo‘yicha xabar olish to‘xtatiladi.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(old == null ? 'Yoqish' : 'O‘chirish'),
              ),
            ],
          ),
    );
    if (yes != true || !mounted || saving) return;
    setState(() => saving = true);
    try {
      if (old == null) {
        await api.career(
          'posts/saved-searches',
          method: 'POST',
          data: {
            'query': applied,
            'post_type': 'JOB',
            'notify': true,
            if (local) ...{
              'district_id': district?.id,
              'region_id': district?.region?.id,
            },
          },
        );
      } else {
        await api.career('posts/saved-searches/${old['id']}', method: 'DELETE');
      }
      await readAlerts();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'O‘zgarish saqlanmadi. Qidiruv takrorlanmaganini va ulanishni tekshiring.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final changed = input.text.trim() != applied;
    final summary = salarySummary(
      jobs.where((p) => p.jobType == (daily ? 'DAILY' : 'FULL_TIME')).toList(),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Menga mos ishlar')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            TextField(
              controller: input,
              maxLength: 120,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => refresh(),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Kasb yoki kalit so‘z',
                suffixIcon: IconButton(
                  tooltip: 'Qidirish',
                  icon: const Icon(Icons.search),
                  onPressed: refresh,
                ),
              ),
            ),
            if (titles.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Rezyumem bo‘yicha qidirish'),
              Wrap(
                spacing: 6,
                children: [
                  for (final t in titles)
                    ActionChip(
                      label: Text(t),
                      onPressed: () {
                        input.text = t;
                        refresh();
                      },
                    ),
                ],
              ),
            ],
            Wrap(
              spacing: 8,
              children: [
                if (district?.id != null)
                  FilterChip(
                    label: Text(district?.name ?? 'Mening hududim'),
                    selected: local,
                    onSelected: (v) {
                      local = v;
                      refresh();
                    },
                  ),
                FilterChip(
                  label: const Text('Kunlik ishlar'),
                  selected: daily,
                  onSelected: (v) {
                    daily = v;
                    today = false;
                    refresh();
                  },
                ),
                FilterChip(
                  label: const Text('Bugun boshlanadi'),
                  selected: today,
                  onSelected: (v) {
                    today = v;
                    daily = v;
                    refresh();
                  },
                ),
              ],
            ),
            if (me == null)
              TextButton(
                onPressed: () => Get.toNamed('/login'),
                child: const Text('Bildirishnomalar uchun kirish'),
              )
            else ...[
              if (alertError)
                TextButton(
                  onPressed: readAlerts,
                  child: const Text('Bildirishnomalarni qayta yuklash'),
                ),
              if (!changed &&
                  !daily &&
                  applied.isNotEmpty &&
                  (!local || district?.region?.id != null) &&
                  !alerts.any(
                    (a) =>
                        a['query'].toString().toLowerCase() ==
                            applied.toLowerCase() &&
                        a['district_id'] == (local ? district?.id : null),
                  ))
                OutlinedButton.icon(
                  onPressed: saving ? null : () => toggle(),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('Yangi ishlar haqida xabar olish'),
                ),
              if (alerts.isNotEmpty)
                ExpansionTile(
                  title: Text('Bildirishnomalar (${alerts.length})'),
                  children: [
                    for (final a in alerts)
                      ListTile(
                        title: Text(a['query']),
                        subtitle: Text(
                          a['district_id'] == null
                              ? 'Barcha hududlar'
                              : a['district_id'] == district?.id
                              ? district?.name ?? 'Hudud'
                              : 'Tanlangan hudud',
                        ),
                        trailing: IconButton(
                          tooltip: 'O‘chirish',
                          onPressed: saving ? null : () => toggle(a),
                          icon: const Icon(Icons.notifications_off_outlined),
                        ),
                      ),
                  ],
                ),
            ],
            const Divider(),
            if (changed)
              FilledButton(onPressed: refresh, child: const Text('Qidirish'))
            else if (loading)
              const LinearProgressIndicator()
            else if (failed)
              TextButton(onPressed: refresh, child: const Text('Qayta urinish'))
            else if (jobs.isEmpty)
              const Text('Mos ish topilmadi. Qidiruvni kengaytirib ko‘ring.')
            else ...[
              if (summary.isNotEmpty)
                Text('${daily ? 'Kunlik' : 'Doimiy'} ishlar · $summary'),
              if (summary.isNotEmpty && me != null)
                TextButton.icon(
                  onPressed:
                      () => Get.to(
                        () => AiAssistantScreen(
                          draft:
                              'Maosh tahlili. ${daily ? "Kunlik" : "Doimiy"} ishlar. $summary. Bu raqam nimani bildiradi?',
                        ),
                      ),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Maoshni AI bilan tahlil qilish'),
                ),
              for (final p in jobs)
                Card(
                  child: ListTile(
                    title: Text(p.title ?? 'Ish'),
                    subtitle: Text(
                      [
                        if (p.district?.name != null) p.district!.name!,
                        if (p.salaryFrom != null &&
                            num.tryParse(p.salaryFrom!) != null)
                          '${amount(num.parse(p.salaryFrom!))} so‘mdan',
                        if (applied.isNotEmpty &&
                            p.title?.toLowerCase().contains(
                                  applied.toLowerCase(),
                                ) ==
                                true)
                          'Kasb mos',
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Get.to(() => PostDetailScreen(post: p)),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
