import '../../profile/views/account_ui.dart' show accountBar;
import '../quick_assist.dart';
import '../voice_input.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../common/widgets/emoji_picker_sheet.dart';
import '../../../config/theme/app_colors.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../main/views/post_detail_screen.dart';

class AiAssistantScreen extends StatefulWidget {
  final bool resume;

  final String draft;
  const AiAssistantScreen({super.key, this.resume = false, this.draft = ''});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _api = Get.find<ApiController>();
  final _focus = FocusNode();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];

  bool _loading = true;
  bool _sending = false;
  bool _enabled = false;
  int _remaining = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _input.text = widget.draft;
    _load();
  }

  @override
  void dispose() {
    _focus.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _messageFor(Object error) {
    if (error is DioException) {
      final body = error.response?.data;
      if (body is Map && body['message'] != null) {
        final detail = body['message'];
        return detail is List ? detail.join(', ') : '$detail';
      }
      if (error.response?.statusCode == 429) {
        return 'Bugungi limit tugadi. Ertaga yana urinib ko‘ring.';
      }
    }
    return 'Yordamchiga ulanib bo‘lmadi. Internetni tekshirib, qayta urinib ko‘ring.';
  }

  void _apply(Map<String, dynamic> response) {
    final payload =
        response['data'] is Map
            ? Map<String, dynamic>.from(response['data'] as Map)
            : response;
    final rows = payload['messages'];
    setState(() {
      _messages =
          rows is List
              ? rows
                  .whereType<Map>()
                  .map((row) => Map<String, dynamic>.from(row))
                  .toList()
              : [];
      _enabled = payload['enabled'] == true;
      _remaining = (payload['remaining_today'] as num?)?.toInt() ?? 0;
      _error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _load() async {
    final token = Get.find<FuncController>().getToken();
    if (token == null || token.isEmpty) {
      setState(() {
        _loading = false;
        _error =
            'Ish yoki xizmatni qidirishingiz mumkin. Murakkab savollar uchun tizimga kiring.';
      });
      return;
    }
    try {
      final response = await _api.fetchAiChat();
      if (mounted) _apply(response);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send([String? example]) async {
    final message = (example ?? _input.text).trim();
    if (message.isEmpty || _sending || _loading) return;
    FocusScope.of(context).unfocus();
    if (RegExp(r'\+?998(?:[\s()-]*\d){9}').hasMatch(message)) {
      setState(() => _error = 'Qidiruv uchun telefon raqamini olib tashlang.');
      return;
    }
    final quick =
        widget.resume ||
                widget.draft.isNotEmpty ||
                message.contains('ish suhbatiga')
            ? null
            : simpleLookup(message);
    if (quick == null && (!_enabled || _remaining < 1)) {
      setState(
        () =>
            _error =
                'Oddiy qidiruv uchun “ish” yoki “xizmat” deb yozing. AI uchun tizimga kiring yoki kunlik limit yangilanishini kuting.',
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (quick != null) {
        final items = await _api.assistantLookup(quick.type, quick.query);
        if (!mounted) return;
        _input.clear();
        setState(() {
          _messages.addAll([
            {'role': 'user', 'content': message},
            {
              'role': 'assistant',
              'content':
                  items.isEmpty
                      ? 'Mos e’lon topilmadi. Kasb yoki hududni o‘zgartirib ko‘ring.'
                      : '${quick.type == "JOB" ? "Ishlar" : "Xizmatlar"} · ${quick.query} · ${items.length} ta natija',
              'extra': {
                'suggestions': [
                  for (final p in items)
                    {
                      'id': p.id,
                      'title': p.title,
                      'post_type': p.postType,
                      'district': p.district?.name,
                    },
                ],
              },
            },
          ]);
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.jumpTo(_scroll.position.maxScrollExtent);
          }
        });
        return;
      }
      final response = await _api.sendAiChat(
        widget.resume
            ? 'Rezyume tuzish yoki yaxshilashga yordam ber. $message'
            : message,
      );
      if (!mounted) return;
      _input.clear();
      _apply(response);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _clear() async {
    final okay = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Suhbatni tozalash'),
            content: const Text('AI yordamchi bilan yozishmalar o‘chiriladi.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tozalash'),
              ),
            ],
          ),
    );
    if (okay != true) return;
    try {
      if (Get.find<FuncController>().getToken()?.isNotEmpty != true) {
        setState(() => _messages.clear());
        return;
      }
      await _api.clearAiChat();
      if (mounted) _load();
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    }
  }

  Future<void> _openPost(Map<String, dynamic> item) async {
    final id = (item['id'] as num?)?.toInt();
    if (id == null) return;
    try {
      final post = await _api.fetchPostDetail(id);
      if (post != null && mounted) Get.to(() => PostDetailScreen(post: post));
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'E’lonni ochib bo‘lmadi. Keyinroq qayta urinib ko‘ring.',
        );
      }
    }
  }

  Future<void> _reviewResume(Map<String, dynamic> draft) async {
    final title = TextEditingController(text: '${draft['title'] ?? ''}');
    final content = TextEditingController(text: '${draft['content'] ?? ''}');
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Rezyume qoralamasi'),
            content: SizedBox(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: title,
                      maxLength: 120,
                      decoration: const InputDecoration(labelText: 'Sarlavha'),
                    ),
                    TextField(
                      controller: content,
                      maxLines: 10,
                      maxLength: 5000,
                      decoration: const InputDecoration(
                        labelText: 'Rezyume matni',
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Saqlangandan keyin rezyumeni Profil → Rezyumelarim bo‘limida tahrirlashingiz mumkin.',
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hozircha yo‘q'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tasdiqlab saqlash'),
              ),
            ],
          ),
    );
    if (confirmed == true &&
        title.text.trim().isNotEmpty &&
        content.text.trim().isNotEmpty) {
      final saved = await _api.createResume(
        title: title.text.trim(),
        content: content.text.trim(),
        education: const [],
        experience: const [],
        isPublic: false,
      );
      if (mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Rezyume saqlandi. Profilingizdan ko‘rishingiz mumkin.',
            ),
          ),
        );
      }
    }
    title.dispose();
    content.dispose();
  }

  Widget _messageCard(Map<String, dynamic> message) {
    final user = message['role'] == 'user';
    final extras =
        message['extra'] is Map
            ? Map<String, dynamic>.from(message['extra'] as Map)
            : <String, dynamic>{};
    final suggestions =
        extras['suggestions'] is List
            ? extras['suggestions'] as List
            : const [];
    final draft = extras['resume_draft'];
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: user ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: user ? colors.primary : colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${message['content'] ?? ''}',
                style: TextStyle(
                  color: user ? colors.onPrimary : colors.onSurface,
                  height: 1.35,
                ),
              ),
              for (final raw in suggestions)
                if (raw is Map) ...[
                  const SizedBox(height: 9),
                  _suggestion(Map<String, dynamic>.from(raw)),
                ],
              if (draft is Map) ...[
                const SizedBox(height: 12),
                Text(
                  '${draft['title'] ?? 'Rezyume'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 5),
                Text(
                  '${draft['content'] ?? ''}',
                  maxLines: 8,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed:
                      () => _reviewResume(Map<String, dynamic>.from(draft)),
                  icon: const Icon(LucideIcons.fileCheck),
                  label: const Text('Ko‘rish va tasdiqlash'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _suggestion(Map<String, dynamic> item) {
    final title = '${item['title'] ?? 'E’lon'}';
    final place = '${item['district'] ?? ''}'.trim();
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openPost(item),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(
                item['post_type'] == 'SERVICE'
                    ? LucideIcons.wrench
                    : LucideIcons.briefcaseBusiness,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (place.isNotEmpty)
                      Text(place, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(LucideIcons.chevronRight, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: accountBar(
        context,
        widget.resume ? 'Rezyume yordamchisi' : 'AI yordamchi',
        actions: [
          if (_messages.isNotEmpty && !_sending)
            IconButton(
              onPressed: _clear,
              tooltip: 'Suhbatni tozalash',
              icon: const Icon(LucideIcons.trash2),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child:
                  _loading
                      ? const Center(child: CircularProgressIndicator())
                      : ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (_messages.isEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(22),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xff092657),
                                    Color(0xff3037ae),
                                    Color(0xff7843cf),
                                  ],
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.smart_toy_rounded,
                                    size: 44,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      widget.resume
                                          ? 'Tajriba va ko‘nikmalaringizni ayting'
                                          : 'Qanday yordam kerak?',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 19,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              widget.resume
                                  ? 'Ma’lumotlaringiz asosida rezyume qoralamasini tayyorlayman.'
                                  : 'Bir xabarda yozing yoki ayting. Kasb va hududni ko‘rsating.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            for (final prompt
                                in widget.resume
                                    ? [
                                      'Rezyume tuzib ber',
                                      'Rezyumeni yaxshilash',
                                    ]
                                    : [
                                      'Qo‘qonda ish kerak',
                                      'Qo‘qonda santexnik xizmati kerak',
                                      'Masofaviy ish kerak',
                                      'Meni ish suhbatiga tayyorlang',
                                    ])
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: OutlinedButton(
                                  onPressed: () {
                                    _input.text = prompt;
                                    _input.selection = TextSelection.collapsed(
                                      offset: prompt.length,
                                    );
                                  },
                                  child: Text(prompt),
                                ),
                              ),
                          ],
                          for (final message in _messages)
                            _messageCard(message),
                          if (_sending)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: CircularProgressIndicator(),
                              ),
                            ),
                        ],
                      ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Text(_error!, style: TextStyle(color: colors.error)),
              ),
            if (!_loading && MediaQuery.viewInsetsOf(context).bottom == 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Ovoz nutq xizmati orqali matnga aylanadi. AI so‘rovlari tarixda saqlanadi.',
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            if (_enabled && MediaQuery.viewInsetsOf(context).bottom == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: Text(
                  'Bugun qolgan so‘rovlar: $_remaining',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Padding(
              key: const ValueKey('assistant-composer'),
              padding: const EdgeInsets.fromLTRB(8, 6, 12, 10),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Emoji',
                    icon: const Icon(LucideIcons.smile),
                    onPressed:
                        _enabled
                            ? () => EmojiPickerSheet.show(context, _input)
                            : null,
                  ),
                  Expanded(
                    child: TextField(
                      focusNode: _focus,
                      controller: _input,
                      maxLines: 3,
                      minLines: 1,
                      maxLength: 1200,
                      enabled: !_loading && !_sending,
                      decoration: InputDecoration(
                        hintText: 'Yordamchiga yozing...',
                        counterText: '',
                      ),
                    ),
                  ),
                  if (!_sending && !_loading) VoiceInput(_input, limit: 1200),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: IconButton.filled(
                      tooltip: 'Yuborish',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primaryNavy,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: .12),
                        disabledForegroundColor: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: .38),
                        minimumSize: const Size(48, 48),
                      ),
                      icon:
                          _sending
                              ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : Icon(LucideIcons.send),
                      onPressed: !_loading && !_sending ? _send : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
