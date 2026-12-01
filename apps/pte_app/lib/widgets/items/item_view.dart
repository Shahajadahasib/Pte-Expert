import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../audio/audio_service.dart';
import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import '../audio/listening_frame.dart';
import 'blanks_view.dart';
import 'choice_view.dart';
import 'dictation_view.dart';
import 'highlight_words_view.dart';
import 'reorder_view.dart';
import 'typed_blanks_view.dart';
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
    this.audio,
    this.examAudio = false,
    this.onAudioInterrupted,
  });

  final Item item;
  final Map<String, Object?> response;
  final ResponseChanged onChanged;
  final LocalScore? reveal;

  /// Locks the answer without revealing anything (exam: submitting/expired).
  final bool readOnly;

  /// Plays listening prompts. Without it, listening items say the audio is
  /// unavailable.
  final AudioService? audio;

  /// Exam audio policy (autoplay once, no controls) instead of practice.
  final bool examAudio;

  /// Exam: an audio interruption was recorded (D-07).
  final VoidCallback? onAudioInterrupted;

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    if (item.spec.section != Section.listening) return body;
    final a = audio;
    if (a == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Card(
            key: ValueKey('audio-missing'),
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('Audio is not available here.'),
            ),
          ),
          body,
        ],
      );
    }
    return ListeningFrame(
      item: item,
      audio: a,
      exam: examAudio,
      onInterrupted: onAudioInterrupted,
      child: body,
    );
  }

  Widget _body(BuildContext context) {
    final locked = reveal != null || readOnly;
    switch (item.type) {
      case TaskType.listeningMultipleChoiceSingle:
      case TaskType.listeningMultipleChoiceMultiple:
      case TaskType.highlightCorrectSummary:
      case TaskType.selectMissingWord:
        return ChoiceView(
          item: item,
          multiple: item.type == TaskType.listeningMultipleChoiceMultiple,
          response: response,
          onChanged: locked ? null : onChanged,
          reveal: reveal?.objective,
        );
      case TaskType.listeningFillInBlanks:
        return TypedBlanksView(
          item: item,
          response: response,
          onChanged: locked ? null : onChanged,
          reveal: reveal?.objective,
        );
      case TaskType.highlightIncorrectWords:
        return HighlightWordsView(
          item: item,
          response: response,
          onChanged: locked ? null : onChanged,
          reveal: reveal?.objective,
        );
      case TaskType.writeFromDictation:
        return DictationView(
          item: item,
          response: response,
          onChanged: locked ? null : onChanged,
        );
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
      case TaskType.summarizeSpokenText:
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
            'build yet (speaking tasks need recording, a later phase).',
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
  // Listening (FT2)
  TaskType.summarizeSpokenText,
  TaskType.listeningMultipleChoiceMultiple,
  TaskType.listeningFillInBlanks,
  TaskType.highlightCorrectSummary,
  TaskType.listeningMultipleChoiceSingle,
  TaskType.selectMissingWord,
  TaskType.highlightIncorrectWords,
  TaskType.writeFromDictation,
};

/// Task types whose current scoring is the deterministic Form check only.
const Set<TaskType> formOnlyScoringTypes = {
  TaskType.summarizeWrittenText,
  TaskType.writeEssay,
  TaskType.summarizeSpokenText,
};
