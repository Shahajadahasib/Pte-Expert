import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Re-order Paragraphs: drag boxes into order.
///
/// Simplification: the real test uses two panels (source and target). Here
/// one reorderable list starts in the shuffled order and the whole list is
/// submitted. **[UNDECIDED]** Phase 2 adds the two-panel interaction.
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

  List<String> get order =>
      ((response['order'] as List?)?.cast<String>()) ?? item.shuffled;

  @override
  Widget build(BuildContext context) {
    final current = order;
    final correctPairs = (reveal?.correctUnits ?? const []).cast<String>();
    final tiles = [
      for (var i = 0; i < current.length; i++)
        Card(
          key: ValueKey(current[i]),
          color: reveal == null
              ? null
              : markColor(
                  context,
                  correct:
                      i < current.length - 1 &&
                      correctPairs.contains('${current[i]}>${current[i + 1]}'),
                ),
          child: ListTile(
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(item.paragraphs[current[i]] ?? current[i]),
            trailing: onChanged == null
                ? null
                : ReorderableDragStartListener(
                    index: i,
                    child: const Icon(Icons.drag_handle),
                  ),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Drag the paragraphs into the correct order.',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (onChanged == null)
          ...tiles
        else
          ReorderableListView(
            shrinkWrap: true,
            buildDefaultDragHandles: false,
            physics: const NeverScrollableScrollPhysics(),
            onReorder: (oldIndex, newIndex) {
              // onReorder reports newIndex as if the item were still in the
              // list, so moving down needs -1.
              final next = [...current];
              if (newIndex > oldIndex) newIndex -= 1;
              next.insert(newIndex, next.removeAt(oldIndex));
              onChanged!({'order': next});
            },
            children: tiles,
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
