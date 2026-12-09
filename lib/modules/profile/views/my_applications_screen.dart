import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../controllers/api_controller.dart';

class MyApplicationsScreen extends StatefulWidget {
  const MyApplicationsScreen({super.key});

  @override
  State<MyApplicationsScreen> createState() => _MyApplicationsScreenState();
}

class _MyApplicationsScreenState extends State<MyApplicationsScreen> {
  final _api = Get.find<ApiController>();
  List<Map<String, dynamic>> _applications = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries = await _api.fetchMyApplications();
      if (mounted) setState(() => _applications = entries);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Murojaatlarni yuklab bo‘lmadi. Qayta urinib ko‘ring.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _withdraw(Map<String, dynamic> application) async {
    final id = application['id'];
    if (id is! int) return;
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Murojaatni qaytarib olish'),
        content: const Text('Ushbu ishga yuborgan murojaatingiz bekor qilinadi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Qoldirish'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Qaytarib olish'),
          ),
        ],
      ),
    );
    if (approved != true) return;
    try {
      await _api.withdrawApplication(id);
      await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Murojaatni qaytarib olib bo‘lmadi.')),
        );
      }
    }
  }

  String _status(String? raw) => switch (raw?.toLowerCase()) {
    'accepted' => 'Qabul qilindi',
    'rejected' => 'Rad etildi',
    'withdrawn' => 'Qaytarib olindi',
    _ => 'Ko‘rib chiqilmoqda',
  };

  String _date(Object? raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)}.${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  @override
  Widget build(BuildContext context) => AppScreen(
    title: 'Murojaatlarim',
    child: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
            ? AppEmptyState(
                icon: LucideIcons.circleAlert,
                title: _error!,
                actionLabel: 'Qayta urinish',
                onAction: _reload,
              )
            : _applications.isEmpty
                ? const AppEmptyState(
                    icon: LucideIcons.fileText,
                    title: 'Hozircha murojaatlar yo‘q',
                    message: 'Ish e’loniga rezyume yuborganingizda u shu yerda ko‘rinadi.',
                  )
                : RefreshIndicator(
                    onRefresh: _reload,
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _applications.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final application = _applications[index];
                        final post = application['post'];
                        final title = post is Map
                            ? post['title']?.toString() ?? 'E’lon'
                            : 'E’lon';
                        final status = application['status']?.toString();
                        final message = application['message']?.toString();
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(title, style: Theme.of(context).textTheme.titleMedium),
                                const SizedBox(height: 8),
                                Text(_status(status), style: TextStyle(
                                  color: status == 'rejected'
                                      ? Theme.of(context).colorScheme.error
                                      : Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                )),
                                const SizedBox(height: 4),
                                Text(_date(application['created_at'])),
                                if (message != null && message.trim().isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(message),
                                ],
                                if (status == 'pending') ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () => _withdraw(application),
                                    child: const Text('Qaytarib olish'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
  );
}
