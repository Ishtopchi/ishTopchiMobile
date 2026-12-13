import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../controllers/api_controller.dart';

/// Hidden until the server has an AI key and the feature is enabled.
class AiAssistButton extends StatefulWidget {
  const AiAssistButton({
    super.key,
    required this.purpose,
    required this.prompt,
    required this.onUse,
  });

  final String purpose;
  final String Function() prompt;
  final ValueChanged<String> onUse;

  @override
  State<AiAssistButton> createState() => _AiAssistButtonState();
}

class _AiAssistButtonState extends State<AiAssistButton> {
  late final Future<Map<String, dynamic>?> _status = _check();

  Future<Map<String, dynamic>?> _check() async {
    try {
      final status = await Get.find<ApiController>().fetchAiStatus();
      return status;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _status,
    builder: (context, snapshot) {
      final status = snapshot.data;
      if (status == null ||
          status['enabled'] != true ||
          (status['remaining_today'] as num? ?? 0) <= 0) {
        return const SizedBox.shrink();
      }
      return Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          icon: const Icon(LucideIcons.sparkles, size: 18),
          label: const Text('AI yordam'),
          onPressed: () async {
            final result = await showDialog<String>(
              context: context,
              builder:
                  (context) => _AiAssistDialog(
                    purpose: widget.purpose,
                    initialPrompt: widget.prompt(),
                    provider: status['provider'] as String? ?? 'openai',
                  ),
            );
            if (result != null && mounted) widget.onUse(result);
          },
        ),
      );
    },
  );
}

class _AiAssistDialog extends StatefulWidget {
  const _AiAssistDialog({
    required this.purpose,
    required this.initialPrompt,
    required this.provider,
  });

  final String purpose;
  final String initialPrompt;
  final String provider;

  @override
  State<_AiAssistDialog> createState() => _AiAssistDialogState();
}

class _AiAssistDialogState extends State<_AiAssistDialog> {
  late final TextEditingController _prompt = TextEditingController(
    text:
        widget.initialPrompt.length > 1500
            ? widget.initialPrompt.substring(0, 1500)
            : widget.initialPrompt,
  );
  String? _answer;
  String? _error;
  bool _loading = false;
  bool _consent = false;

  @override
  void dispose() {
    _prompt.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (_loading ||
        _prompt.text.trim().length < 3 ||
        (widget.provider == 'gemini' && !_consent)) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _answer = null;
    });
    try {
      final answer = await Get.find<ApiController>().askAi(
        purpose: widget.purpose,
        prompt: _prompt.text,
      );
      if (mounted) setState(() => _answer = answer);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'AI hozir javob bera olmadi. Keyinroq urinib ko‘ring.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('AI yordam'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Nima yozmoqchi ekaningizni qisqacha tushuntiring.'),
            const SizedBox(height: 12),
            TextField(
              controller: _prompt,
              maxLength: 1500,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Masalan: tikuvchi kerak, ish vaqti 9:00–18:00',
              ),
            ),
            if (widget.provider == 'gemini')
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _consent,
                onChanged: (value) => setState(() => _consent = value ?? false),
                title: const Text('Matnni AIga yuborishga roziman'),
                subtitle: const Text(
                  'Matn Google Gemini’ga yuboriladi. Bepul rejimda Google undan '
                  'xizmatini yaxshilash uchun foydalanishi mumkin. Telefon, '
                  'hujjat raqami va boshqa maxfiy ma’lumotlarni kiritmang.',
                ),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_answer != null) ...[
              const SizedBox(height: 10),
              const Text(
                'Taklif:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SelectableText(_answer!),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _loading ? null : () => Navigator.pop(context),
        child: const Text('Yopish'),
      ),
      FilledButton.icon(
        onPressed:
            _loading || (widget.provider == 'gemini' && !_consent)
                ? null
                : _generate,
        icon:
            _loading
                ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                : const Icon(LucideIcons.sparkles, size: 17),
        label: const Text('Taklif olish'),
      ),
      if (_answer != null)
        FilledButton(
          onPressed: () => Navigator.pop(context, _answer),
          child: const Text('Qo‘llash'),
        ),
    ],
  );
}
