import 'package:pte_core/pte_core.dart';

import '../content/item.dart';

/// Result of scoring a response on this device.
///
/// Exactly one of [objective] / [form] is set. Writing items only get the
/// deterministic Form check here. Content, grammar and vocabulary need the
/// server-side writing pipeline (Phase 6).
class LocalScore {
  const LocalScore({this.objective, this.form});
  final ObjectiveScore? objective;
  final FormResult? form;
}

/// Scores a response with the published rules in `pte_core`.
///
/// Response payloads:
/// - single choice: `{'selected': 'B'}`
/// - multiple choice: `{'selected': ['A','C']}`
/// - re-order: `{'order': ['P1','P2',...]}`
/// - blanks: `{'blanks': ['word', null, ...]}`
/// - writing: `{'text': '...'}`
///
/// Throws [StateError] if the item has no answer key (Exam Mode payload).
/// Exam scoring is the server's job.
LocalScore scoreLocally(Item item, Map<String, Object?> response) {
  final key = item.answerKey;
  switch (item.type) {
    case TaskType.summarizeWrittenText:
      return LocalScore(
        form: summarizeWrittenTextForm(response['text'] as String? ?? ''),
      );
    case TaskType.writeEssay:
      return LocalScore(
        form: writeEssayForm(response['text'] as String? ?? ''),
      );
    case TaskType.summarizeSpokenText:
      return LocalScore(
        form: summarizeSpokenTextForm(response['text'] as String? ?? ''),
      );
    default:
      break;
  }
  if (key == null) {
    throw StateError('Item ${item.id} has no answer key on this device');
  }
  switch (item.type) {
    case TaskType.readingMultipleChoiceSingle:
    case TaskType.listeningMultipleChoiceSingle:
    case TaskType.highlightCorrectSummary:
    case TaskType.selectMissingWord:
      return LocalScore(
        objective: scoreSingleAnswer(
          selected: response['selected'] as String?,
          correct: key['correct'] as String,
        ),
      );
    case TaskType.readingMultipleChoiceMultiple:
    case TaskType.listeningMultipleChoiceMultiple:
      return LocalScore(
        objective: scoreMultipleAnswers(
          selected: ((response['selected'] as List?) ?? const [])
              .cast<String>()
              .toSet(),
          correct: (key['correct'] as List).cast<String>().toSet(),
        ),
      );
    case TaskType.reorderParagraphs:
      return LocalScore(
        objective: scoreReorder(
          response: ((response['order'] as List?) ?? const []).cast<String>(),
          key: (key['order'] as List).cast<String>(),
        ),
      );
    case TaskType.readingFillInBlanks:
    case TaskType.readingWritingFillInBlanks:
      final keys = _blankKeys(key);
      return LocalScore(
        objective: scoreChoiceBlanks(
          responses: _blankResponses(response, keys.length),
          keys: keys,
        ),
      );
    case TaskType.listeningFillInBlanks:
      final keys = _blankKeys(key);
      return LocalScore(
        objective: scoreTypedBlanks(
          responses: _blankResponses(response, keys.length),
          keys: keys,
        ),
      );
    default:
      throw UnsupportedError('Local scoring for ${item.type} is not available');
  }
}

List<Set<String>> _blankKeys(Map<String, Object?> key) => [
  for (final b in key['blanks'] as List) (b as List).cast<String>().toSet(),
];

List<String?> _blankResponses(Map<String, Object?> r, int n) {
  final given = ((r['blanks'] as List?) ?? const []).cast<String?>();
  return List<String?>.generate(n, (i) => i < given.length ? given[i] : null);
}
