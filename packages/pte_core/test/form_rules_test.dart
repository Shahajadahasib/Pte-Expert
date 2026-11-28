import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

String nWords(int n, {String word = 'word'}) => List.filled(n, word).join(' ');

void main() {
  group('word counting', () {
    test('hyphenated and contracted words count once', () {
      expect(wordCount("It's a well-known, long-term issue."), 5);
    });
    test('numbers count as words', () {
      expect(wordCount('In 2024 about 35% of 1,200 people agreed'), 9);
    });
    test('empty', () => expect(wordCount('   '), 0));
  });

  group('Summarize Written Text form (5-75 words, one sentence)', () {
    test('valid single sentence', () {
      final r = summarizeWrittenTextForm(
          'Urban trees reduce heat, improve health and save energy, although '
          'planting them requires long-term funding.');
      expect(r.band, 1);
      expect(r.issues, isEmpty);
    });
    test('boundaries 5 and 75 accepted, 4 and 76 rejected', () {
      expect(summarizeWrittenTextForm('${nWords(5)}.').band, 1);
      expect(summarizeWrittenTextForm('${nWords(75)}.').band, 1);
      expect(summarizeWrittenTextForm('${nWords(4)}.').issues,
          contains(FormIssue.tooFewWords));
      expect(summarizeWrittenTextForm('${nWords(76)}.').issues,
          contains(FormIssue.tooManyWords));
    });
    test('two sentences gives form 0 and gates the item', () {
      final r = summarizeWrittenTextForm(
          'Trees cool cities. They also improve public health overall.');
      expect(r.band, 0);
      expect(r.issues, contains(FormIssue.notOneSentence));
      expect(r.gatesItemToZero, isTrue);
    });
    test('abbreviations and decimals do not split sentences', () {
      final r = summarizeWrittenTextForm(
          'Costs rose 2.5 times in the U.S. because of e.g. energy prices.');
      expect(r.issues, isNot(contains(FormIssue.notOneSentence)));
    });
    test('all capitals gives form 0', () {
      expect(
          summarizeWrittenTextForm('TREES COOL CITIES AND HELP PEOPLE.').issues,
          contains(FormIssue.allCapitals));
    });
    test('missing full stop is a warning only', () {
      final r = summarizeWrittenTextForm('Trees cool cities and help people');
      expect(r.band, 1);
      expect(r.warnings, contains(FormIssue.missingTerminalPunctuation));
    });
  });

  group('Write Essay form bands', () {
    String essay(int n) => '${nWords(n)}.';
    final cases = {
      119: 0, 120: 1, 199: 1, 200: 2, 300: 2, 301: 1, 380: 1, 381: 0, //
    };
    cases.forEach((n, band) {
      test('$n words -> $band',
          () => expect(writeEssayForm(essay(n)).band, band));
    });
    test('no punctuation -> 0', () {
      expect(writeEssayForm(nWords(250)).issues,
          contains(FormIssue.noPunctuation));
    });
    test('bullets only -> 0', () {
      final text =
          List.generate(60, (i) => '- point number $i is listed here, briefly.')
              .join('\n');
      expect(writeEssayForm(text).issues, contains(FormIssue.bulletsOnly));
    });
  });

  group('Summarize Spoken Text form bands', () {
    final cases = {39: 0, 40: 1, 49: 1, 50: 2, 70: 2, 71: 1, 100: 1, 101: 0};
    cases.forEach((n, band) {
      test('$n words -> $band',
          () => expect(summarizeSpokenTextForm('${nWords(n)}.').band, band));
    });
  });

  test('spelling bands', () {
    expect(spellingBand(0), 2);
    expect(spellingBand(1), 1);
    expect(spellingBand(2), 0);
    expect(spellingBand(9), 0);
    expect(() => spellingBand(-1), throwsArgumentError);
  });
}
