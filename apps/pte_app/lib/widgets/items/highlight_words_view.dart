import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Highlight Incorrect Words: tap words in the transcript that differ from
/// what the speaker says. Tap again to remove the highlight.
class HighlightWordsView extends StatelessWidget {
  const HighlightWordsView({
    super.key,
    required this.item,
    required this.response,
    required this.onChanged,
    this.reveal,
  });

  final Item item;
  final Map<String, Object?> response;
  final ResponseChanged? onChanged;
  final ObjectiveScore? reveal;

  static List<String> tokens(Item item) =>
      (item.content['display_text'] as String? ?? '').split(' ');

  Set<int> get _selected =>
      ((response['highlighted'] as List?) ?? const []).cast<int>().toSet();

  @override
  Widget build(BuildContext context) {
    final words = tokens(item);
    final sel = _selected;
    final r = reveal;
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 2,
      runSpacing: 6,
      children: [
        for (var i = 0; i < words.length; i++)
          InkWell(
            key: ValueKey('word-$i'),
            onTap: onChanged == null
                ? null
                : () {
                    final next = {...sel};
                    next.contains(i) ? next.remove(i) : next.add(i);
                    onChanged!({'highlighted': next.toList()..sort()});
                  },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
              decoration: BoxDecoration(
                color: r != null
                    ? markColor(
                        context,
                        correct: r.correctUnits.contains(i)
                            ? true
                            : r.incorrectUnits.contains(i)
                            ? false
                            : null,
                      )
                    : sel.contains(i)
                    ? Colors.yellow.shade300
                    : null,
                border: r != null && r.missedUnits.contains(i)
                    ? Border.all(color: Colors.green, width: 2)
                    : null,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                words[i],
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: sel.contains(i) && r == null ? scheme.onSurface : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
