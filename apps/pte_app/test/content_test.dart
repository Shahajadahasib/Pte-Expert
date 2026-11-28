import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/scoring/item_scorer.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';

void main() {
  final items = loadSampleItems();

  test('sample bank parses and every item has a supported type', () {
    expect(items, isNotEmpty);
    expect(
      items.map((i) => i.id).toSet().length,
      items.length,
      reason: 'ids must be unique',
    );
  });

  test('every objective item scores full marks with its own key', () {
    for (final item in items) {
      final key = item.answerKey!;
      final Map<String, Object?> perfect = switch (item.type) {
        TaskType.readingMultipleChoiceSingle => {'selected': key['correct']},
        TaskType.readingMultipleChoiceMultiple => {'selected': key['correct']},
        TaskType.reorderParagraphs => {'order': key['order']},
        TaskType.readingFillInBlanks || TaskType.readingWritingFillInBlanks => {
          'blanks': [for (final b in key['blanks'] as List) (b as List).first],
        },
        _ => const {},
      };
      if (perfect.isEmpty) continue;
      final s = scoreLocally(item, perfect).objective!;
      expect(s.points, s.maxPoints, reason: item.id);
    }
  });

  test('blank answer keys are present in the offered options', () {
    for (final item in items.where(
      (i) =>
          i.type == TaskType.readingFillInBlanks ||
          i.type == TaskType.readingWritingFillInBlanks,
    )) {
      final keys = item.answerKey!['blanks'] as List;
      expect(keys.length, item.blankCount, reason: item.id);
      for (var b = 0; b < keys.length; b++) {
        final offered = item.type == TaskType.readingFillInBlanks
            ? item.wordBank
            : item.blankOptions[b];
        for (final k in keys[b] as List) {
          expect(offered, contains(k), reason: '${item.id} blank $b');
        }
      }
    }
  });

  test('re-order items: shuffled is a permutation of the key', () {
    for (final item in items.where(
      (i) => i.type == TaskType.reorderParagraphs,
    )) {
      final key = (item.answerKey!['order'] as List).cast<String>();
      expect(item.shuffled.toSet(), key.toSet());
      expect(item.shuffled, isNot(equals(key)));
    }
  });

  test('model answer for SWT passes the published form rule', () {
    final swt = items.firstWhere(
      (i) => i.type == TaskType.summarizeWrittenText,
    );
    expect(summarizeWrittenTextForm(swt.modelAnswer!).band, 1);
  });

  test('exam payload strips answers and explanations', () {
    for (final item in items) {
      final e = item.forExam();
      expect(e.answerKey, isNull);
      expect(e.modelAnswer, isNull);
      expect(e.explanation, isNull);
    }
  });
}
