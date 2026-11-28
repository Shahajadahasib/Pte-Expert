import 'package:material_ui/material_ui.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Reading & Writing FIB (dropdown per blank) and Reading FIB (word bank).
///
/// The word-bank variant uses a dropdown of the bank, minus words already
/// used, instead of drag and drop, so it is usable on small phones. Scoring
/// is the same. **[UNDECIDED]** whether Exam Mode needs true drag and drop.
class BlanksView extends StatelessWidget {
  const BlanksView({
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

  List<String?> get _blanks {
    final given = ((response['blanks'] as List?) ?? const []).cast<String?>();
    return List<String?>.generate(
      item.blankCount,
      (i) => i < given.length ? given[i] : null,
    );
  }

  List<String> _optionsFor(int i, List<String?> blanks) {
    if (item.type == TaskType.readingWritingFillInBlanks) {
      return item.blankOptions[i];
    }
    final used = {
      for (var j = 0; j < blanks.length; j++)
        if (j != i && blanks[j] != null) blanks[j]!,
    };
    return item.wordBank.where((w) => !used.contains(w)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final blanks = _blanks;
    final segs = item.segments;
    final spans = <InlineSpan>[];
    for (var i = 0; i < segs.length; i++) {
      spans.add(TextSpan(text: segs[i]));
      if (i < blanks.length) {
        final correct = reveal == null
            ? null
            : reveal!.correctUnits.contains(i)
            ? true
            : false;
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              key: ValueKey('blank-$i'),
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: markColor(context, correct: correct),
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(4),
              ),
              child: DropdownButton<String>(
                value: blanks[i],
                hint: Text('(${i + 1})'),
                underline: const SizedBox.shrink(),
                items: [
                  for (final o in _optionsFor(i, blanks))
                    DropdownMenuItem(value: o, child: Text(o)),
                ],
                onChanged: onChanged == null
                    ? null
                    : (v) {
                        final next = [...blanks];
                        next[i] = v;
                        onChanged!({'blanks': next});
                      },
              ),
            ),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (item.type == TaskType.readingFillInBlanks)
          Wrap(
            spacing: 6,
            children: [for (final w in item.wordBank) Chip(label: Text(w))],
          ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: spans,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 2),
          ),
        ),
      ],
    );
  }
}
