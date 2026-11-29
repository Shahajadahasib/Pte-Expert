import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import 'blanks_view.dart';
import 'choice_view.dart';
import 'reorder_view.dart';
import 'writing_view.dart';

typedef ResponseChanged = void Function(Map<String, Object?> response);

/// Renders any supported item. The same widgets are used in both modes.
///
/// [reveal] is null in Examination Mode: widgets must show no correctness
/// information unless it is set (Teacher Mode, after "Check").
class ItemView extends StatelessWidget {
  const ItemView({
    super.key,
    required this.item,
    required this.response,
    required this.onChanged,
    this.reveal,
    this.readOnly = false,
  });

  final Item item;
  final Map<String, Object?> response;
  final ResponseChanged onChanged;
  final LocalScore? reveal;

  /// Locks the answer without revealing anything (exam: submitting/expired).
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final locked = reveal != null || readOnly;
    switch (item.type) {
      case TaskType.readingMultipleChoiceSingle:
      case TaskType.readingMultipleChoiceMultiple:
        return ChoiceView(
          item: item,
          multiple: item.type == TaskType.readingMultipleChoiceMultiple,
          response: response,
          onChanged: locked ? null : onChanged,
          reveal: reveal?.objective,
        );
      case TaskType.reorderParagraphs:
        return ReorderView(
          item: item,
          response: response,
          onChanged: locked ? null : onChanged,
          reveal: reveal?.objective,
        );
      case TaskType.readingFillInBlanks:
      case TaskType.readingWritingFillInBlanks:
        return BlanksView(
          item: item,
          response: response,
          onChanged: locked ? null : onChanged,
          reveal: reveal?.objective,
        );
      case TaskType.summarizeWrittenText:
      case TaskType.writeEssay:
        return WritingView(
          item: item,
          response: response,
          onChanged: locked ? null : onChanged,
        );
      default:
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            '${item.spec.displayName} is not available in this '
            'build yet (audio tasks arrive in Phase 2 and 5).',
          ),
        );
    }
  }
}

/// Colours used to mark correctness in Teacher Mode.
Color? markColor(BuildContext context, {required bool? correct}) {
  if (correct == null) return null;
  final scheme = Theme.of(context).colorScheme;
  return correct ? Colors.green.shade100 : scheme.errorContainer;
}

/// Task types that have a working question screen in this build.
const Set<TaskType> supportedPracticeTypes = {
  TaskType.readingMultipleChoiceSingle,
  TaskType.readingMultipleChoiceMultiple,
  TaskType.reorderParagraphs,
  TaskType.readingFillInBlanks,
  TaskType.readingWritingFillInBlanks,
  TaskType.summarizeWrittenText,
  TaskType.writeEssay,
};

/// Task types whose current scoring is the deterministic Form check only.
const Set<TaskType> formOnlyScoringTypes = {
  TaskType.summarizeWrittenText,
  TaskType.writeEssay,
  TaskType.summarizeSpokenText,
};
