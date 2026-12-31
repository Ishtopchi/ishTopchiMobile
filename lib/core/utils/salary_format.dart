import 'package:flutter/services.dart';

String formatSalary(dynamic value) {
  if (value == null) return 'Noma’lum';
  final raw = value.toString().trim();
  if (raw.isEmpty) return 'Noma’lum';

  final parsed = num.tryParse(raw.replaceAll(',', '.'));
  final digits =
      parsed == null
          ? raw.replaceAll(RegExp(r'\D'), '')
          : parsed.round().toString();
  if (digits.isEmpty) return 'Noma’lum';

  final grouped = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) grouped.write(' ');
    grouped.write(digits[index]);
  }
  return grouped.toString();
}

int? parseServicePrice(String raw) {
  final value = int.tryParse(raw.replaceAll(' ', ''));
  return value != null && value > 0 && value <= 9999999999999 ? value : null;
}

String salaryDigits(String value) => value.replaceAll(RegExp(r'\D'), '');

class SalaryInputFormatter extends TextInputFormatter {
  const SalaryInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = salaryDigits(newValue.text);
    if (digits.isEmpty) return const TextEditingValue();

    final caretDigitCount =
        salaryDigits(
          newValue.text.substring(
            0,
            newValue.selection.extentOffset.clamp(0, newValue.text.length),
          ),
        ).length;
    final formatted = formatSalary(digits);
    var caret = 0;
    var seenDigits = 0;
    while (caret < formatted.length && seenDigits < caretDigitCount) {
      if (formatted[caret] != ' ') seenDigits++;
      caret++;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: caret),
    );
  }
}
