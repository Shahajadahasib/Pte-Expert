import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Multiple Choice (single or multiple answers) on a reading passage.
class ChoiceView extends StatelessWidget {
  const ChoiceView({
    super.key,
    required this.item,
    required this.multiple,
    required this.response,
    required this.onChanged,
    this.reveal,
  });

  final Item item;
  final bool multiple;
  final Map<String, Object?> response;
  final ResponseChanged? onChanged;
  final ObjectiveScore? reveal;

  Set<String> get _selected {
    final s = response['selected'];
    if (s is String) return {s};
    if (s is List) return s.cast<String>().toSet();
    return {};
  }

  bool? _correctness(String key) {
    final r = reveal;
    if (r == null) return null;
    if (r.correctUnits.contains(key)) return true;
    if (r.incorrectUnits.contains(key)) return false;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final missed = reveal?.missedUnits ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.passage.isNotEmpty) ...[
          SelectableText(
            item.passage,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
        ],
        Text(item.question, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final e in item.options.entries)
          Container(
            key: ValueKey('option-${e.key}'),
            margin: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(
              color: markColor(context, correct: _correctness(e.key)),
              border: missed.contains(e.key)
                  ? Border.all(color: Colors.green, width: 2)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            child: multiple
                ? CheckboxListTile(
                    value: selected.contains(e.key),
                    title: Text('${e.key}. ${e.value}'),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: onChanged == null
                        ? null
                        : (v) {
                            final next = {...selected};
                            v == true ? next.add(e.key) : next.remove(e.key);
                            onChanged!({'selected': next.toList()..sort()});
                          },
                  )
                : ListTile(
                    leading: Icon(
                      selected.contains(e.key)
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    title: Text('${e.key}. ${e.value}'),
                    onTap: onChanged == null
                        ? null
                        : () => onChanged!({'selected': e.key}),
                  ),
          ),
      ],
    );
  }
}
