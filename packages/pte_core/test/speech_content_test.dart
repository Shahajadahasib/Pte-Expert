import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

void main() {
  const ref = 'The lecture will be moved to the main hall';

  group('word alignment (Read Aloud content errors)', () {
    test('perfect reading has zero errors', () {
      expect(alignWords(reference: ref, spoken: ref).errors, 0);
    });
    test('counts replacement, omission and insertion each as one error', () {
      final a = alignWords(
          reference: ref,
          spoken: 'So the lecture will be moving to the hall');
      expect(a.substitutions, 1); // moved -> moving
      expect(a.omissions, 1); // main
      expect(a.insertions, 1); // so
      expect(a.errors, 3);
    });
    test('fillers are ignored', () {
      final a = alignWords(
          reference: ref, spoken: 'um the lecture uh will be moved to the main hall');
      expect(a.errors, 0);
    });
    test('equal-cost alignments still give the same error count', () {
      // 'the main hall' vs 'main big hall' can align two ways at cost 2.
      expect(
          alignWords(reference: 'to the main hall', spoken: 'to main big hall')
              .errors,
          2);
    });
    test('empty speech = all omissions', () {
      expect(alignWords(reference: ref, spoken: '').omissions, 9);
    });
  });

  group('Repeat Sentence content band', () {
    test('3: all words in sequence', () {
      expect(repeatSentenceContentBand(reference: ref, spoken: ref), 3);
    });
    test('3 even with hesitations', () {
      expect(
          repeatSentenceContentBand(
              reference: ref,
              spoken: 'the lecture um will be moved to the main hall'),
          3);
    });
    test('2: at least half in sequence', () {
      expect(
          repeatSentenceContentBand(
              reference: ref, spoken: 'the lecture will be moved to hall'),
          2);
    });
    test('1: under half', () {
      expect(
          repeatSentenceContentBand(
              reference: ref, spoken: 'lecture moved somewhere'),
          1);
    });
    test('0: almost nothing', () {
      expect(repeatSentenceContentBand(reference: ref, spoken: 'hall'), 0);
      expect(repeatSentenceContentBand(reference: ref, spoken: ''), 0);
    });
    test('out-of-order words do not count as in sequence', () {
      expect(
          wordsInSequence(reference: 'a b c d', spoken: 'd c b a'), 1);
    });
  });
}
