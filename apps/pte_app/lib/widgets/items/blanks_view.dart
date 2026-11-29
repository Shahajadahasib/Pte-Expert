import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Fill in the Blanks.
///
/// - **Reading & Writing FIB:** one dropdown per gap (as in the real test).
/// - **Reading FIB (drag and drop):** a word bank with real drag-and-drop
///   (long-press then drag onto a gap). Accessible tap alternative: tap a word
///   to select it, then tap a gap to place it. Tapping a filled gap returns its
///   word to the bank. Dropping on a filled gap swaps the words.
///
/// Scoring is unchanged: +1 per correctly completed blank ([scoreChoiceBlanks]).
class BlanksView extends StatefulWidget {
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

  @override
  State<BlanksView> createState() => _BlanksViewState();
}

class _BlanksViewState extends State<BlanksView> {
  String? _selectedWord; // tap-to-place selection

  Item get item => widget.item;
  bool get editable => widget.onChanged != null;
  bool get isWordBank => item.type == TaskType.readingFillInBlanks;

  List<String?> get _blanks {
    final given = ((widget.response['blanks'] as List?) ?? const [])
        .cast<String?>();
    return List<String?>.generate(
      item.blankCount,
      (i) => i < given.length ? given[i] : null,
    );
  }

  List<String> get _bankRemaining {
    final used = _blanks.whereType<String>().toList();
    final remaining = [...item.wordBank];
    for (final w in used) {
      remaining.remove(w);
    }
    return remaining;
  }

  void _setBlank(int i, String? word) {
    final next = [..._blanks];
    // Swapping only applies to the word bank, where each word exists once.
    // Dropdown gaps are independent: the same word may be correct in several
    // gaps (Review 1, R1).
    if (isWordBank && word != null) {
      final from = next.indexOf(word);
      if (from >= 0 && from != i) {
        next[from] = next[i]; // word moved from another gap: swap
      }
    }
    next[i] = word;
    widget.onChanged!({'blanks': next});
  }

  void _tapGap(int i) {
    if (!editable) return;
    final current = _blanks[i];
    if (_selectedWord != null) {
      _setBlank(i, _selectedWord);
      setState(() => _selectedWord = null);
    } else if (current != null) {
      _setBlank(i, null); // back to the bank
    }
  }

  bool? _correct(int i) {
    final r = widget.reveal;
    if (r == null) return null;
    return r.correctUnits.contains(i);
  }

  Widget _gap(BuildContext context, int i) {
    final word = _blanks[i];
    final decoration = BoxDecoration(
      color: markColor(context, correct: _correct(i)),
      border: Border.all(color: Theme.of(context).dividerColor),
      borderRadius: BorderRadius.circular(4),
    );
    if (!isWordBank) {
      return Container(
        key: ValueKey('blank-$i'),
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: decoration,
        child: DropdownButton<String>(
          value: word,
          hint: Text('(${i + 1})'),
          underline: const SizedBox.shrink(),
          items: [
            for (final o in item.blankOptions[i])
              DropdownMenuItem(value: o, child: Text(o)),
          ],
          onChanged: editable ? (v) => _setBlank(i, v) : null,
        ),
      );
    }
    return DragTarget<String>(
      onAcceptWithDetails: editable ? (d) => _setBlank(i, d.data) : null,
      builder: (context, candidates, _) => Semantics(
        button: editable,
        label: word == null ? 'Gap ${i + 1}, empty' : 'Gap ${i + 1}: $word',
        child: InkWell(
          key: ValueKey('gap-$i'),
          onTap: () => _tapGap(i),
          child: Container(
            constraints: const BoxConstraints(minWidth: 72, minHeight: 36),
            margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: decoration.copyWith(
              border: Border.all(
                color: candidates.isNotEmpty || _selectedWord != null
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).dividerColor,
              ),
            ),
            child: Text(word ?? '(${i + 1})', textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }

  Widget _bank(BuildContext context) {
    final words = _bankRemaining;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final w in words)
          editable
              ? LongPressDraggable<String>(
                  key: ValueKey('bank-$w'),
                  data: w,
                  feedback: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(16),
                    child: Chip(label: Text(w)),
                  ),
                  child: ChoiceChip(
                    label: Text(w),
                    selected: _selectedWord == w,
                    onSelected: (sel) =>
                        setState(() => _selectedWord = sel ? w : null),
                  ),
                )
              : Chip(label: Text(w)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final segs = item.segments;
    final spans = <InlineSpan>[];
    for (var i = 0; i < segs.length; i++) {
      spans.add(TextSpan(text: segs[i]));
      if (i < item.blankCount) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _gap(context, i),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isWordBank) ...[
          Text(
            editable
                ? 'Drag words into the gaps, or tap a word and then a gap. '
                      'Tap a filled gap to remove its word.'
                : 'Word bank',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          _bank(context),
          const SizedBox(height: 8),
        ],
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
