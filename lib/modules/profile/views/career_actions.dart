import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/api_controller.dart';
import '../../../core/models/resumes_model.dart';

class ReadyToday extends StatefulWidget {
  const ReadyToday(this.cvs, {super.key});
  final List<ResumesData> cvs;
  @override
  State<ReadyToday> createState() => _ReadyTodayState();
}

class _ReadyTodayState extends State<ReadyToday> {
  final api = Get.find<ApiController>();
  Map? active;
  bool busy = true, failed = false;
  @override
  void initState() {
    super.initState();
    request();
  }

  Future<void> request([
    String method = 'GET',
    Map<String, dynamic>? body,
  ]) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final data = await api.career('career/ready', method: method, data: body);
      active = data is Map ? data : null;
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit() async {
    final cvs = widget.cvs.where((c) => c.id != null && c.isPublic).toList();
    if (cvs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Avval rezyumeni tahrirlab, “Ochiq rezyume”ni yoqing.'),
        ),
      );
      return;
    }
    int id = cvs.first.id!;
    String area = '', pay = '';
    final key = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            scrollable: true,
            title: const Text('Bugun ishga tayyorman'),
            content: Form(
              key: key,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Hudud va kunlik haq ochiq rezyumeda bugun Toshkent vaqti bilan 24:00 gacha ko‘rinadi.',
                  ),
                  DropdownButtonFormField<int>(
                    initialValue: id,
                    isExpanded: true,
                    items: [
                      for (final c in cvs)
                        DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            c.title ?? 'Rezyume',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => id = v!,
                  ),
                  TextFormField(
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Ishlash hududi',
                    ),
                    onChanged: (s) => area = s.trim(),
                    validator: (_) => area.isEmpty ? 'Hudud kiriting' : null,
                  ),
                  TextFormField(
                    maxLength: 9,
                    decoration: const InputDecoration(
                      labelText: 'Kunlik haq (so‘m)',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (s) => pay = s,
                    validator:
                        (_) =>
                            (int.tryParse(pay) ?? 0) <= 0
                                ? 'Musbat summa kiriting'
                                : null,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) Navigator.pop(ctx, true);
                },
                child: const Text('Ko‘rsatish'),
              ),
            ],
          ),
    );
    if (ok == true && mounted)
      await request('PUT', {
        'resume_id': id,
        'area': area,
        'pay': int.parse(pay),
      });
  }

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(
        active == null ? Icons.work_outline : Icons.check_circle_outline,
      ),
      title: Text(
        failed
            ? 'Qayta tekshirish'
            : active == null
            ? 'Bugun ishga tayyorman'
            : 'Bugun bo‘shman · O‘chirish',
      ),
      subtitle: Text(
        failed
            ? 'Holatni aniqlab bo‘lmadi'
            : active == null
            ? 'Hudud va kunlik haqni belgilang'
            : '${active!['area']} · ${active!['pay']} so‘m · 24:00 gacha',
      ),
      trailing:
          busy
              ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(),
              )
              : const Icon(Icons.chevron_right),
      onTap:
          busy
              ? null
              : failed
              ? () => request()
              : active == null
              ? edit
              : () => request('DELETE'),
    ),
  );
}

Future<void> rateEmployer(BuildContext context, int id) async {
  final stars = await showDialog<int>(
    context: context,
    builder:
        (ctx) => SimpleDialog(
          title: const Text('Ishga qabul jarayonini baholang'),
          children: [
            for (int i = 5; i >= 1; i--)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, i),
                child: Text('$i / 5   ${'★' * i}'),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Bekor qilish'),
            ),
          ],
        ),
  );
  if (stars == null || !context.mounted) return;
  String message;
  try {
    await Get.find<ApiController>().career(
      'career/ratings/$id',
      method: 'PUT',
      data: {'stars': stars},
    );
    message = 'Bahoyingiz saqlandi: $stars / 5';
  } catch (_) {
    message = 'Bahoni saqlab bo‘lmadi.';
  }
  if (context.mounted)
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
}

class EmployerScore extends StatefulWidget {
  const EmployerScore(this.id, {super.key});
  final int id;
  @override
  State<EmployerScore> createState() => _EmployerScoreState();
}

class _EmployerScoreState extends State<EmployerScore> {
  late final score = Get.find<ApiController>().career(
    'career/employer/${widget.id}',
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
    future: score,
    builder: (_, snap) {
      final s = snap.data;
      if (s is! Map || s['score'] == null) return const SizedBox.shrink();
      return Text(
        '★ ${s['score']} / 5 · Ishga qabul jarayoni (${s['votes']} ta baho)',
      );
    },
  );
}
