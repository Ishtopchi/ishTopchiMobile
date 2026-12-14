import 'package:flutter/material.dart';

/// Small built-in emoji palette for chat inputs. No sticker downloads or tracking.
class EmojiPickerSheet {
  static const emojis = [
    '😀',
    '😊',
    '😂',
    '😍',
    '🥰',
    '😎',
    '🙂',
    '😉',
    '👍',
    '👎',
    '👏',
    '🙏',
    '👋',
    '🤝',
    '💪',
    '👌',
    '❤️',
    '💙',
    '🔥',
    '🎉',
    '✅',
    '⭐',
    '💼',
    '📍',
  ];

  static Future<void> show(
    BuildContext context,
    TextEditingController input,
  ) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final emoji in emojis)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(context, emoji),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 27),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
    );
    if (selected == null) return;
    final value = input.value;
    final start =
        value.selection.start >= 0 ? value.selection.start : value.text.length;
    final end =
        value.selection.end >= 0 ? value.selection.end : value.text.length;
    final updated = value.text.replaceRange(start, end, selected);
    input.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + selected.length),
    );
  }
}
