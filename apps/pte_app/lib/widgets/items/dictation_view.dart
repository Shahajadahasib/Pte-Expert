import 'package:flutter/material.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Write from Dictation: one text field, autocorrect off.
class DictationView extends StatefulWidget {
  const DictationView({
    super.key,
    required this.item,
    required this.response,
    required this.onChanged,
  });

  final Item item;
  final Map<String, Object?> response;
  final ResponseChanged? onChanged;

  @override
  State<DictationView> createState() => _DictationViewState();
}

class _DictationViewState extends State<DictationView> {
  late final TextEditingController _c = TextEditingController(
    text: widget.response['text'] as String? ?? '',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Type the sentence exactly as you hear it.',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      const SizedBox(height: 8),
      TextField(
        key: const ValueKey('dictation-field'),
        controller: _c,
        readOnly: widget.onChanged == null,
        autocorrect: false,
        enableSuggestions: false,
        spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
        decoration: const InputDecoration(border: OutlineInputBorder()),
        onChanged: (t) => widget.onChanged?.call({'text': t}),
      ),
    ],
  );
}
