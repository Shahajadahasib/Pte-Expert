import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Listening Fill in the Blanks: transcript with typed gaps. Spellcheck and
/// autocorrect are off, as in the test.
class TypedBlanksView extends StatefulWidget {
  const TypedBlanksView({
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
  State<TypedBlanksView> createState() => _TypedBlanksViewState();
}

class _TypedBlanksViewState extends State<TypedBlanksView> {
  late final List<TextEditingController> _c = [
    for (var i = 0; i < widget.item.blankCount; i++)
      TextEditingController(text: _given(i) ?? ''),
  ];

  String? _given(int i) {
    final b = (widget.response['blanks'] as List?) ?? const [];
    return i < b.length ? b[i] as String? : null;
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    widget.onChanged?.call({
      'blanks': [
        for (final c in _c) c.text.trim().isEmpty ? null : c.text.trim(),
      ],
    });
  }

  @override
  Widget build(BuildContext context) {
    final segs = widget.item.segments;
    final r = widget.reveal;
    final children = <InlineSpan>[];
    for (var i = 0; i < segs.length; i++) {
      children.add(TextSpan(text: segs[i]));
      if (i < segs.length - 1) {
        final correct = r?.correctUnits.contains(i);
        children.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              width: 130,
              margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              color: markColor(context, correct: correct),
              child: TextField(
                key: ValueKey('gap-$i'),
                controller: _c[i],
                readOnly: widget.onChanged == null,
                autocorrect: false,
                enableSuggestions: false,
                spellCheckConfiguration:
                    const SpellCheckConfiguration.disabled(),
                textCapitalization: TextCapitalization.none,
                decoration: const InputDecoration(
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => _changed(),
              ),
            ),
          ),
        );
      }
    }
    return Text.rich(
      TextSpan(
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 2.2),
        children: children,
      ),
    );
  }
}
