import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../controllers/api_controller.dart';

class PhoneLinkDialog extends StatefulWidget {
  const PhoneLinkDialog({super.key});

  @override
  State<PhoneLinkDialog> createState() => _PhoneLinkDialogState();
}

class _PhoneLinkDialogState extends State<PhoneLinkDialog> {
  final api = Get.find<ApiController>();
  final phone = TextEditingController(text: '+998');
  final code = TextEditingController();
  String? fingerprint;
  String? error;
  bool busy = false;

  @override
  void dispose() {
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  String get normalizedPhone => '+${phone.text.replaceAll(RegExp(r'\D'), '')}';

  String _message(Object exception) {
    if (exception is DioException) {
      final body = exception.response?.data;
      final text = body is Map ? body['message'] : null;
      if (text == 'PHONE_NUMBER_NOT_AVAILABLE') {
        return 'Bu raqamga Telegram orqali kod yuborib bo‘lmadi. Telegram akkauntingiz raqamini tekshiring yoki boshqa raqam kiriting.';
      }
      if (text is String && text.isNotEmpty) return text;
      if (exception.response?.statusCode == 429) {
        return 'Ko‘p kod so‘raldi. Birozdan keyin qayta urinib ko‘ring.';
      }
    }
    return 'So‘rov bajarilmadi. Qayta urinib ko‘ring.';
  }

  Future<void> _requestCode() async {
    if (busy) return;
    if (!RegExp(r'^\+998\d{9}$').hasMatch(normalizedPhone)) {
      setState(() => error = 'To‘g‘ri telefon raqamini kiriting.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final token = await api.requestPhoneLink(normalizedPhone);
      if (mounted) setState(() => fingerprint = token);
    } catch (e) {
      if (mounted) setState(() => error = _message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirm() async {
    if (busy || fingerprint == null) return;
    if (!RegExp(r'^\d{6}$').hasMatch(code.text)) {
      setState(() => error = 'Telegramdagi 6 xonali kodni kiriting.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await api.confirmPhoneLink(normalizedPhone, code.text, fingerprint!);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => error = _message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Telefon raqamni tasdiqlash'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Raqam sizga tegishli ekanini Telegramga yuborilgan kod bilan tasdiqlang.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phone,
              enabled: !busy && fingerprint == null,
              keyboardType: TextInputType.phone,
              maxLength: 13,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[+\d]')),
              ],
              decoration: const InputDecoration(labelText: 'Telefon raqam'),
            ),
            if (fingerprint != null) ...[
              TextField(
                controller: code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Telegram kodi'),
              ),
              TextButton(
                onPressed:
                    busy
                        ? null
                        : () => setState(() {
                          fingerprint = null;
                          code.clear();
                        }),
                child: const Text('Raqamni o‘zgartirish'),
              ),
            ],
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Bekor qilish'),
        ),
        FilledButton(
          onPressed:
              busy
                  ? null
                  : fingerprint == null
                  ? _requestCode
                  : _confirm,
          child: Text(
            busy
                ? 'Kutilmoqda…'
                : fingerprint == null
                ? 'Kod yuborish'
                : 'Tasdiqlash',
          ),
        ),
      ],
    );
  }
}
