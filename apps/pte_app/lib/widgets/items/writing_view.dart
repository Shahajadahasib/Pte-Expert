import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import 'item_view.dart';

/// Summarize Written Text / Write Essay editor with a live word counter.
///
/// The counter only shows the count, never a judgement, so it is also safe in
/// Examination Mode. The real test shows a word count too.
class WritingView extends StatefulWidget {
  const WritingView({
    super.key,
    required this.item,
    required this.response,
    required this.onChanged,
  });

  final Item item;
  final Map<String, Object?> response;
  final ResponseChanged? onChanged;

  @override
  State<WritingView> createState() => _WritingViewState();
}

class _WritingViewState extends State<WritingView> {
  late final TextEditingController _c = TextEditingController(
    text: widget.response['text'] as String? ?? '',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEssay = widget.item.type == TaskType.writeEssay;
    final isSst = widget.item.type == TaskType.summarizeSpokenText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(
          isEssay || isSst ? widget.item.prompt : widget.item.passage,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
        Text(
          isEssay
              ? 'Write an essay of 200-300 words.'
              : isSst
              ? 'Write a summary of 50-70 words.'
              : 'Summarise the passage in one sentence of 5-75 words.',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('writing-field'),
          controller: _c,
          readOnly: widget.onChanged == null,
          minLines: isEssay ? 12 : (isSst ? 6 : 4),
          maxLines: null,
          autocorrect: false, // the real test has no spell-checker
          enableSuggestions: false,
          spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onChanged: (t) {
            setState(() {});
            widget.onChanged?.call({'text': t});
          },
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            'Total Word Count: ${wordCount(_c.text)}',
            key: const ValueKey('word-count'),
          ),
        ),
      ],
    );
  }
}
