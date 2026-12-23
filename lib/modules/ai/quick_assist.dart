import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/api_controller.dart';
import '../../core/utils/home_search.dart';
import 'voice_input.dart';

/// Convert commonly dictated quantities while keeping the original description.
String spokenNumbers(String value) {
  const words = {
    'bir': 1,
    'ikki': 2,
    'uch': 3,
    'to‘rt': 4,
    'besh': 5,
    'olti': 6,
    'yetti': 7,
    'sakkiz': 8,
    'to‘qqiz': 9,
    'o‘n': 10,
  };
  final raw = value.replaceAll(RegExp(r"['’ʻ]"), '‘');
  return raw
      .replaceAllMapped(
        RegExp(
          r'\b(bir|ikki|uch|to‘rt|besh|olti|yetti|sakkiz|to‘qqiz|o‘n)(?=dan\b|\s+(?:kun|million|ming|mln|yuz))',
        ),
        (m) => words[m[1]].toString(),
      )
      .replaceAllMapped(RegExp(r'\b([1-9]) yuz(?= ming)'), (m) => '${m[1]}00');
}

class JobNote {
  JobNote(String input) {
    final phoneMatch = RegExp(
      r'(?<!\d)(?:\+?998[\s-]*)?\(?([3589]\d)\)?[\s-]*(\d{3})[\s-]*(\d{2})[\s-]*(\d{2})(?!\d)',
    ).firstMatch(input);
    if (phoneMatch != null &&
        (phoneMatch[0]!.contains('998') &&
                phoneMatch[0]!.replaceAll(RegExp(r'\D'), '').length == 12 ||
            RegExp(
              r'tel|aloqa|raqam',
              caseSensitive: false,
            ).hasMatch(input.substring(0, phoneMatch.start)))) {
      phone = phoneMatch.groups([1, 2, 3, 4]).join();
      input = input
          .replaceFirst(phoneMatch[0]!, '')
          .replaceAll(
            RegExp(
              r'\b(?:tel(?:efon)?|aloqa|raqam)\s*:?\s*(?=[,.;]|$)',
              caseSensitive: false,
            ),
            '',
          );
    }
    body = input.trim();
    final normalized = spokenNumbers(body.toLowerCase());
    kind =
        RegExp(
              r'masofaviy|masofadan|onlayn|online|frilan|remote',
            ).hasMatch(normalized)
            ? 'REMOTE'
            : RegExp(
              r'kunlik|kunga|vaqtinchalik|kuniga|kunlikka',
            ).hasMatch(normalized)
            ? 'DAILY'
            : 'JOB';
    title =
        body
            .split(
              RegExp(
                r'[\n,;.!?]|\s+(?:oylik|maosh|ish vaqti|talablar|kuniga|to‘lov)\b',
                caseSensitive: false,
              ),
            )
            .first
            .trim()
            .characters
            .take(120)
            .toString();
    final shift = RegExp(
      r'\b([01]?\d|2[0-3])[:.]([0-5]\d)\s*(?:dan|[–—-])\s*([01]?\d|2[0-3])[:.]([0-5]\d)\b',
    ).firstMatch(normalized);
    if (shift != null) {
      hours = '${shift[1]}:${shift[2]} – ${shift[3]}:${shift[4]}';
    }
    final plainHours = RegExp(
      r'\b([01]?\d|2[0-3])\s*dan\s*([01]?\d|2[0-3])\s*gacha',
    ).firstMatch(normalized);
    if (plainHours != null && normalized.contains('soat')) {
      hours = '${plainHours[1]}:00 – ${plainHours[2]}:00';
    }
    duration =
        RegExp(r'\b([1-5])\s*kun(?:lik|ga)?\b').firstMatch(normalized)?[1];
    requirements =
        RegExp(
          r'\btalab(?:lar)?\s*[:\-]\s*([^.;\n]+)',
          caseSensitive: false,
        ).firstMatch(body)?[1];
    final money = RegExp(
      r'\b(\d+(?:[.,]\d+)?)\s*(mln|million|ming)?\s*(?:dan|[–—-])\s*(\d+(?:[.,]\d+)?)\s*(mln|million|ming)(?=dan|gacha|\b)',
    ).firstMatch(normalized);
    if (money != null) {
      from = _amount(money[1]!, money[2] ?? money[4]!);
      to = _amount(money[3]!, money[4]!);
    } else {
      final single = RegExp(
        r'\b(\d+(?:[.,]\d+)?)\s*(million|mln|ming)(?=dan|gacha|\b)',
      ).firstMatch(normalized);
      if (single != null) {
        from = _amount(single[1]!, single[2]!);
      } else {
        final amounts =
            RegExp(
              r'\b(?:\d{1,3}(?: \d{3}){1,2}|\d{5,8})\b',
            ).allMatches(body).map((e) => e[0]!.replaceAll(' ', '')).toList();
        if (amounts.isNotEmpty &&
            RegExp(
              r"maosh|oylik|kuniga|so[‘’'ʻ]?m|uzs|haqi",
            ).hasMatch(normalized)) {
          from = amounts.first;
          if (amounts.length == 2) to = amounts.last;
        }
      }
    }
  }
  String? _amount(String raw, String unit) {
    final n = double.tryParse(raw.replaceAll(',', '.'));
    if (n == null || !n.isFinite || n <= 0 || n > 999999999) return null;
    return (n * (unit == 'ming' ? 1000 : 1000000)).round().toString();
  }

  late String kind, title, body;
  String? phone, from, to, hours, requirements, duration;

  int? match(List<Map<String, dynamic>> options, String key) {
    String clean(String value) =>
        value.toLowerCase().replaceAll(RegExp(r"['‘’ʻ]"), '').trim();
    final text = ' ${clean(body).replaceAll(RegExp(r"[^a-z0-9а-я]+"), " ")} ';
    final ids = <int>{};
    for (final item in options) {
      final name = clean(
        item[key]?.toString() ?? '',
      ).replaceFirst(RegExp(r' (shahri?|viloyati|tumani)$'), '');
      if (name.length < 3 || item['id'] is! int) continue;
      if ([
        '',
        'da',
        'dan',
        'ga',
      ].any((suffix) => text.contains(' $name$suffix '))) {
        ids.add(item['id'] as int);
      }
    }
    return ids.length == 1 ? ids.first : null;
  }
}

({String type, String query})? simpleLookup(String input, {String? fallback}) {
  final normalized =
      input
          .toLowerCase()
          .replaceAll(
            RegExp(r'\b(manga|shahardan|shahridan|shahrida|shaharda)\b'),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
  final raw =
      (homeSearchProposal(normalized, []) ?? normalized).trim().toLowerCase();
  if (raw.isEmpty ||
      raw.split(RegExp(r'\s+')).length > 5 ||
      RegExp(
        r'\d|rezyume|tavsif|yozib|e.lonni|e.lon ber|tuzib|taklif|taqqosla|yoki|maslahat|emas',
      ).hasMatch(raw)) {
    return null;
  }
  final job = RegExp(r'\b(?:ish|ishlar|vakansiya)\b').hasMatch(raw);
  final service = RegExp(
    r'\b(?:xizmat|xizmatlar|xizmati|usta)\b',
  ).hasMatch(raw);
  if (job && service || !job && !service && fallback == null) return null;
  final query =
      raw
          .replaceAll(
            RegExp(
              r'\b(?:ish|ishlar|vakansiya|xizmat|xizmatlar|xizmati|kerak|top|topib|ber|bering|topish|izlayapman|qidiryapman|menga|bormi)\b',
            ),
            ' ',
          )
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
  return (
    type:
        job
            ? 'JOB'
            : service
            ? 'SERVICE'
            : fallback!,
    query: query,
  );
}

Future<void> suggestService(
  BuildContext context,
  TextEditingController bio,
) async {
  final note = await askOnce(
    context,
    title: 'Xizmat tavsifi',
    hint: 'Qanday xizmat ko‘rsatasiz? Tajriba va shartlarni ayting.',
    action: 'AI ga yuborish',
    online: true,
  );
  if (note == null || !context.mounted) return;
  try {
    final response = await Get.find<ApiController>().sendAiChat(
      'Xizmatim uchun qisqa tavsif yoz. Faqat tayyor tavsifni ber. Yangi faktlar qo‘shma. 450 belgidan oshirma. $note',
    );
    final row = ((response['data'] ?? response)['messages'] as List).last;
    final text = row['content']?.toString().trim() ?? '';
    if (row['role'] != 'assistant' ||
        text.isEmpty ||
        text.length > 500 ||
        row['extra']?['suggestions'] != null) {
      throw const FormatException();
    }
    if (!context.mounted) return;
    final apply = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Tavsif taklifi'),
            content: SingleChildScrollView(child: Text(text)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Tavsifga qo‘yish'),
              ),
            ],
          ),
    );
    if (context.mounted && apply == true) bio.text = text;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tavsif olinmadi. Qayta urinib ko‘ring.')),
      );
    }
  }
}
