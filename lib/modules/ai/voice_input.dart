import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// SpeechToText has a single platform listener for the application.
class VoiceInput extends StatefulWidget {
  const VoiceInput(this.field, {super.key, this.limit = 1200, this.changed});
  final TextEditingController field;
  final int limit;
  final ValueChanged<String>? changed;
  @override
  State<VoiceInput> createState() => _VoiceInputState();
}

class _VoiceInputState extends State<VoiceInput> with WidgetsBindingObserver {
  static final engine = SpeechToText();
  static _VoiceInputState? owner;
  bool active = false;
  int generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && active) cancel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (owner == this) {
      owner = null;
      generation++;
      engine.cancel();
    }
    super.dispose();
  }

  void cancel() {
    generation++;
    owner = null;
    engine.cancel();
    if (mounted) setState(() => active = false);
  }

  void finish([String? message]) {
    if (!mounted || owner != this) return;
    owner = null;
    setState(() => active = false);
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message.tr)));
    }
  }

  Future<void> toggle() async {
    if (active) {
      try {
        await engine.stop();
      } catch (_) {
        finish('Ovozli kiritish to‘xtatildi.');
      }
      return;
    }
    owner?.cancel();
    owner = this;
    final id = ++generation;
    FocusScope.of(context).unfocus();
    setState(() => active = true);
    try {
      final ready = await engine.initialize(
        onStatus: (status) {
          if (status == 'done') owner?.finish();
        },
        onError:
            (_) => owner?.finish(
              'Ovoz aniqlanmadi. Mikrofon ruxsatini tekshiring yoki yozing.',
            ),
      );
      if (!mounted || id != generation || owner != this) return;
      if (!ready) {
        finish(
          'Mikrofon yoki nutqni tanish xizmati mavjud emas. Matn kiriting.',
        );
        return;
      }
      final lang = Get.locale?.languageCode ?? 'uz';
      final locales = await engine.locales();
      if (!mounted || id != generation || owner != this) return;
      final locale = locales.firstWhereOrNull(
        (l) => l.localeId.toLowerCase().split(RegExp('[-_]')).first == lang,
      );
      // Android may list only installed offline languages.
      final preferred = switch (lang) {
        'ru' => 'ru-RU',
        'en' => 'en-US',
        _ => 'uz-UZ',
      };
      final prefix = widget.field.text.trim();
      String last = widget.field.text;
      await engine.listen(
        listenOptions: SpeechListenOptions(
          localeId: locale?.localeId ?? preferred,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
          listenFor: const Duration(seconds: 55),
          pauseFor: const Duration(seconds: 4),
        ),
        onResult: (result) {
          if (!mounted || id != generation || owner != this) return;
          if (last != widget.field.text) {
            cancel();
            return;
          }
          final text = '$prefix ${result.recognizedWords}'.trim();
          last = text.characters.take(widget.limit).toString();
          widget.field.value = TextEditingValue(
            text: last,
            selection: TextSelection.collapsed(offset: last.length),
          );
          widget.changed?.call(last);
          if (result.finalResult) {
            finish(
              text != last
                  ? 'Matn chegarasiga yetildi. Matnni tekshiring.'
                  : null,
            );
          }
        },
      );
    } catch (_) {
      if (id == generation) {
        finish('Ovozni matnga aylantirib bo‘lmadi. Matn kiriting.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: active ? 'Tinglashni to‘xtatish' : 'Ovoz bilan yozish',
    onPressed: toggle,
    icon: Icon(
      active ? Icons.stop_circle : Icons.mic_rounded,
      color: active ? Colors.red : null,
    ),
  );
}

Future<String?> askOnce(
  BuildContext context, {
  required String title,
  required String hint,
  required String action,
  int limit = 500,
  bool online = false,
}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _Request(title, hint, action, limit, online),
);

class _Request extends StatefulWidget {
  const _Request(this.title, this.hint, this.action, this.limit, this.online);
  final String title, hint, action;
  final int limit;
  final bool online;
  @override
  State<_Request> createState() => _RequestState();
}

class _RequestState extends State<_Request> {
  final field = TextEditingController();
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xff7453ea)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: field,
            minLines: 3,
            maxLines: 7,
            maxLength: widget.limit,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintMaxLines: 4,
              suffixIcon: VoiceInput(field, limit: widget.limit),
            ),
          ),
          Text(
            widget.online
                ? 'Matn AI tarixida saqlanadi. Shaxsiy ma’lumotlarni kiritmang.'
                : 'Yozing yoki mikrofonni bosing. Ovoz qurilmaning nutq xizmati orqali matnga aylanadi.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder(
            valueListenable: field,
            builder:
                (_, value, _) => FilledButton.icon(
                  onPressed:
                      value.text.trim().isEmpty
                          ? null
                          : () => Navigator.pop(context, value.text.trim()),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(widget.action),
                ),
          ),
        ],
      ),
    ),
  );
}
