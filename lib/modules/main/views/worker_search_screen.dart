import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/models/resumes_model.dart';
import '../../../core/models/worker_page.dart';
import '../../../controllers/api_controller.dart';
import '../../messages/views/message_detail_screen.dart';

class WorkerSearchScreen extends StatefulWidget {
  const WorkerSearchScreen({super.key, required this.load, this.loadReady});
  final Future<Resumes> Function(String, int)? loadReady;
  final Future<Resumes> Function(String query, int page) load;

  @override
  State<WorkerSearchScreen> createState() => _WorkerSearchScreenState();
}

class _WorkerSearchScreenState extends State<WorkerSearchScreen> {
  final input = TextEditingController();
  final items = <int, ResumesData>{};
  int generation = 0;
  int nextPage = 1;
  bool loading = false, failed = false, login = false, more = false;
  String query = '';
  bool readyOnly = false;
  int? opening;

  Future<void> offer(ResumesData cv) async {
    if (opening != null) return;
    setState(() => opening = cv.id);
    try {
      final api = Get.find<ApiController>();
      final data = await api.career(
        'career/workers/${cv.id}/chat',
        method: 'POST',
      );
      final room = await api.fetchChatRoom(data['id']);
      final me = api.funcController.userMe.value.data?.id;
      if (!mounted) return;
      if (!((room.user1.id == me && room.user2.id == cv.user?.id) ||
          (room.user2.id == me && room.user1.id == cv.user?.id)))
        throw StateError('Nomzod');
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => MessageDetailScreen(
                initialRoom: room,
                draft:
                    'Salom! “${cv.title ?? "Rezyume"}” bo‘yicha sizga ish taklif qilmoqchiman. ',
              ),
        ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chat ochilmadi. Rezyume ochiqligini qayta tekshiring.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => opening = null);
    }
  }

  @override
  void initState() {
    super.initState();
    search();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> search({bool append = false}) async {
    final text = input.text.trim();
    if (loading && (append || text == query)) return;
    final request = ++generation;
    setState(() {
      if (!append) {
        items.clear();
        nextPage = 1;
        query = text;
      }
      loading = true;
      failed = login = more = false;
    });
    try {
      do {
        final result = await (readyOnly ? widget.loadReady! : widget.load)(
          query,
          nextPage,
        );
        if (!mounted || generation != request) return;
        for (final cv in result.data ?? <ResumesData>[]) {
          if (cv.isPublic && cv.id != null) items[cv.id!] = cv;
        }
        more = nextPage < (result.meta?.totalPages ?? 1);
        nextPage++;
      } while (more && items.isEmpty);
    } on WorkerLoginRequired {
      if (mounted && generation == request) {
        items.clear();
        login = true;
      }
    } catch (_) {
      if (mounted && generation == request) failed = true;
    } finally {
      if (mounted && generation == request) setState(() => loading = false);
    }
  }

  void submit() {
    FocusScope.of(context).unfocus();
    search();
  }

  @override
  Widget build(BuildContext context) {
    final rows = items.values.toList();
    final changed = input.text.trim() != query;
    return Scaffold(
      appBar: AppBar(title: const Text('Ishchi qidirish')),
      body: SafeArea(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            if (login) ...[
              const Text(
                'Ochiq rezyumelarni ko‘rish uchun hisobingizga kiring.',
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Get.toNamed('/login'),
                child: const Text('Kirish'),
              ),
            ] else ...[
              TextField(
                maxLength: 120,
                controller: input,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => submit(),
                onChanged: (value) {
                  setState(() {});
                  if (value.isEmpty && query.isNotEmpty) search();
                },
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Kasb yoki ism',
                  suffixIcon:
                      input.text.isEmpty
                          ? null
                          : IconButton(
                            tooltip: 'Tozalash',
                            onPressed: () {
                              input.clear();
                              submit();
                            },
                            icon: const Icon(Icons.close),
                          ),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: loading && !changed ? null : submit,
                icon: const Icon(Icons.search),
                label: const Text('Qidirish'),
              ),
              if (widget.loadReady != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Faqat bugun bo‘shlar'),
                  value: readyOnly,
                  onChanged:
                      loading
                          ? null
                          : (value) {
                            readyOnly = value;
                            submit();
                          },
                ),
              const SizedBox(height: 12),
              if (changed)
                const Text('Natijalarni yangilash uchun “Qidirish”ni bosing.')
              else ...[
                Text(
                  'Ochiq rezyumelar',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final cv in rows)
                  _WorkerCard(
                    key: ValueKey(cv.id),
                    cv: cv,
                    offer: opening == null ? () => offer(cv) : null,
                  ),
                if (loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (failed) ...[
                  const Text('Rezyumelarni yuklab bo‘lmadi.'),
                  TextButton(
                    onPressed: () => search(append: true),
                    child: const Text('Qayta urinish'),
                  ),
                ] else if (more)
                  OutlinedButton(
                    onPressed: () => search(append: true),
                    child: const Text('Yana ko‘rsatish'),
                  )
                else if (rows.isEmpty)
                  Text(
                    query.isEmpty
                        ? 'Hozircha ochiq rezyume yo‘q.'
                        : 'Mos rezyume topilmadi. Boshqa kasb yoki ism kiriting.',
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _WorkerCard extends StatelessWidget {
  const _WorkerCard({super.key, required this.cv, required this.offer});
  final VoidCallback? offer;
  final ResumesData cv;

  String join(List<String?> parts) =>
      parts.map((v) => v?.trim() ?? '').where((v) => v.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) {
    final name =
        [
          cv.user?.firstName,
          cv.user?.lastName,
        ].whereType<String>().join(' ').trim();
    final title = cv.title?.trim() ?? '';
    final details = [
      cv.content?.trim() ?? '',
      for (final job in cv.experience ?? <Experience>[])
        join([job.position, job.company, job.period, job.description]),
      for (final school in cv.education ?? <Education>[])
        join([school.institution, school.field, school.degree, school.period]),
    ].where((s) => s.isNotEmpty).join('\n\n');
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: Text(title.isEmpty ? 'Rezyume' : title),
        subtitle: Text(
          [
            name.isEmpty ? 'Nomzod' : name,
            if (cv.readyUntil?.isAfter(DateTime.now()) == true)
              'Bugun bo‘sh · ${cv.readyArea} · ${cv.dailyPay} so‘m/kun',
          ].join('\n'),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText(
            details.isEmpty ? 'Qo‘shimcha ma’lumot kiritilmagan.' : details,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: offer,
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Chatda ish taklif qilish'),
          ),
        ],
      ),
    );
  }
}
