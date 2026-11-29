import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Re-order Paragraphs with two panels, as in the real test: **Source** (boxes
/// not yet placed) and **Your order** (the answer).
///
/// Interaction (each action has a non-drag alternative for accessibility):
/// - Tap a source box, or long-press and drag it onto "Your order", to append it.
/// - In "Your order": move up / move down buttons; remove sends it back.
///
/// Scoring is unchanged: only the boxes in "Your order" are scored, by
/// correct adjacent pairs ([scoreReorder]). Unplaced boxes earn nothing.
class ReorderView extends StatelessWidget {
  const ReorderView({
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

  List<String> get placed =>
      ((response['order'] as List?)?.cast<String>()) ?? const [];

  List<String> get unplaced =>
      item.shuffled.where((id) => !placed.contains(id)).toList();

  void _set(List<String> order) => onChanged!({'order': order});

  void _add(String id) {
    if (placed.contains(id)) return;
    _set([...placed, id]);
  }

  void _remove(String id) => _set([...placed]..remove(id));

  void _move(int from, int to) {
    if (to < 0 || to >= placed.length) return;
    final next = [...placed];
    next.insert(to, next.removeAt(from));
    _set(next);
  }

  @override
  Widget build(BuildContext context) {
    final editable = onChanged != null;
    final t = Theme.of(context).textTheme;
    final correctPairs = (reveal?.correctUnits ?? const []).cast<String>();

    Widget box(String id, {Widget? trailing, Color? color}) => Card(
      key: ValueKey('ro-box-$id'),
      color: color,
      child: ListTile(
        title: Text(item.paragraphs[id] ?? id),
        trailing: trailing,
      ),
    );

    final source = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Source', style: t.titleSmall),
        if (unplaced.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text('All boxes placed.'),
          ),
        for (final id in unplaced)
          editable
              ? LongPressDraggable<String>(
                  key: ValueKey('ro-source-$id'),
                  data: id,
                  feedback: Material(
                    elevation: 4,
                    child: SizedBox(
                      width: 280,
                      child: ListTile(
                        title: Text(
                          item.paragraphs[id] ?? id,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                  child: Semantics(
                    button: true,
                    label: 'Add to your order',
                    child: InkWell(
                      onTap: () => _add(id),
                      child: box(id, trailing: const Icon(Icons.add)),
                    ),
                  ),
                )
              : box(id),
      ],
    );

    final target = DragTarget<String>(
      onAcceptWithDetails: editable ? (d) => _add(d.data) : null,
      builder: (context, candidates, _) => Container(
        key: const ValueKey('ro-target'),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(
            color: candidates.isNotEmpty
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).dividerColor,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your order', style: t.titleSmall),
            if (placed.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Tap or drag boxes here, in order.'),
              ),
            for (var i = 0; i < placed.length; i++)
              box(
                placed[i],
                color: reveal == null
                    ? null
                    : markColor(
                        context,
                        correct:
                            i < placed.length - 1 &&
                            correctPairs.contains(
                              '${placed[i]}>${placed[i + 1]}',
                            ),
                      ),
                trailing: editable
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: ValueKey('ro-up-${placed[i]}'),
                            tooltip: 'Move up',
                            icon: const Icon(Icons.arrow_upward),
                            onPressed: i == 0 ? null : () => _move(i, i - 1),
                          ),
                          IconButton(
                            key: ValueKey('ro-down-${placed[i]}'),
                            tooltip: 'Move down',
                            icon: const Icon(Icons.arrow_downward),
                            onPressed: i == placed.length - 1
                                ? null
                                : () => _move(i, i + 1),
                          ),
                          IconButton(
                            key: ValueKey('ro-remove-${placed[i]}'),
                            tooltip: 'Back to source',
                            icon: const Icon(Icons.close),
                            onPressed: () => _remove(placed[i]),
                          ),
                        ],
                      )
                    : null,
              ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Put the boxes in the correct order. Only boxes in "Your order" '
          'are scored.',
          style: t.titleMedium,
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) => c.maxWidth >= 720
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: source),
                    const SizedBox(width: 12),
                    Expanded(child: target),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [source, const SizedBox(height: 12), target],
                ),
        ),
        if (reveal != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Green boxes start a correct adjacent pair '
              '(${reveal!.points}/${reveal!.maxPoints} pairs).',
            ),
          ),
      ],
    );
  }
}
