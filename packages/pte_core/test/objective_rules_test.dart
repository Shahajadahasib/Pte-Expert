import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

/// Property-style checks of the published rules, beyond the fixed vectors.
void main() {
  group('Multiple answers (negative marking, min 0)', () {
    test('score never negative and never above number of correct options', () {
      const opts = ['A', 'B', 'C', 'D', 'E'];
      final correct = {'B', 'D'};
      for (var mask = 0; mask < 1 << opts.length; mask++) {
        final sel = {
          for (var i = 0; i < opts.length; i++)
            if (mask & (1 << i) != 0) opts[i],
        };
        final r = scoreMultipleAnswers(selected: sel, correct: correct);
        expect(r.points, inInclusiveRange(0, correct.length));
        final expected =
            sel.intersection(correct).length - sel.difference(correct).length;
        expect(r.points, expected < 0 ? 0 : expected);
      }
    });
    test('empty key is a content error', () {
      expect(() => scoreMultipleAnswers(selected: {'A'}, correct: {}),
          throwsArgumentError);
    });
    test('feedback units are reported', () {
      final r = scoreMultipleAnswers(selected: {'A', 'B'}, correct: {'A', 'C'});
      expect(r.correctUnits, ['A']);
      expect(r.incorrectUnits, ['B']);
      expect(r.missedUnits, ['C']);
    });
  });

  group('Tasks without negative marking', () {
    test('blanks: wrong answers never reduce the score', () {
      final keys = [
        {'a'},
        {'b'},
        {'c'},
      ];
      final r = scoreChoiceBlanks(responses: ['a', 'x', 'y'], keys: keys);
      expect(r.points, 1);
      expect(r.incorrectUnits, [1, 2]);
    });
    test('blank count mismatch is rejected', () {
      expect(
          () => scoreChoiceBlanks(responses: [
                'a'
              ], keys: [
                {'a'},
                {'b'},
              ]),
          throwsArgumentError);
    });
  });

  group('Re-order paragraphs', () {
    test('max is n-1 adjacent pairs', () {
      final r = scoreReorder(
          response: ['A', 'B', 'C', 'D', 'E'], key: ['A', 'B', 'C', 'D', 'E']);
      expect(r.maxPoints, 4);
      expect(r.points, 4);
    });
    test('duplicate ids in key are rejected', () {
      expect(() => scoreReorder(response: ['A'], key: ['A', 'A']),
          throwsArgumentError);
    });
    test('missed pairs are reported for feedback', () {
      final r = scoreReorder(response: ['B', 'A', 'C'], key: ['A', 'B', 'C']);
      expect(r.points, 0);
      expect(r.missedUnits.toSet(), {'A>B', 'B>C'});
    });
  });

  group('Highlight incorrect words', () {
    test('is penalised per wrong highlight', () {
      final r = scoreHighlightIncorrectWords(
          highlighted: {1, 2, 3}, errorIndices: {1, 2, 9});
      expect(r.points, 1); // 2 correct - 1 wrong
    });
  });

  group('Write from dictation', () {
    test('word order does not matter (experimental policy)', () {
      final r = scoreWriteFromDictation(
          response: 'Friday on early close will library the',
          reference: 'The library will close early on Friday');
      expect(r.points, 7);
    });
    test('curly and straight apostrophes are equivalent', () {
      final r = scoreWriteFromDictation(
          response: "The museum's collection",
          reference: 'The museum’s collection');
      expect(r.points, 3);
    });
  });

  group('negative marking only where Pearson specifies it', () {
    test('adding wrong answers never lowers no-penalty item types', () {
      // FIB (choice and typed), Re-order, WFD: no deduction for wrong input.
      final keys = [
        {'a'},
        {'b'},
      ];
      expect(
        scoreChoiceBlanks(responses: ['a', 'zzz'], keys: keys).points,
        scoreChoiceBlanks(responses: ['a', null], keys: keys).points,
      );
      expect(
        scoreTypedBlanks(responses: ['a', 'zzz'], keys: keys).points,
        scoreTypedBlanks(responses: ['a', null], keys: keys).points,
      );
      expect(
        scoreWriteFromDictation(
          response: 'the cat sat junk junk junk',
          reference: 'the cat sat',
        ).points,
        3,
      );
      expect(
        scoreReorder(response: ['A', 'B', 'X'], key: ['A', 'B', 'C']).points,
        1,
      );
    });
    test('MCMA and HIW subtract, floored at zero', () {
      expect(
        scoreMultipleAnswers(selected: {'A', 'X'}, correct: {'A'}).points,
        0,
      );
      expect(
        scoreHighlightIncorrectWords(highlighted: {1, 5}, errorIndices: {1})
            .points,
        0,
      );
    });
  });

  test('WFD assumption is stated', () {
    expect(wfdAssumptionNote, contains('does not publish'));
    expect(wfdAssumptionNote, contains('Neither is'));
  });
}
