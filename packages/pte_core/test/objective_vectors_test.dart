import 'dart:convert';
import 'dart:io';

import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

/// Runs the shared JSON conformance vectors. The Python server port must run
/// the same file.
void main() {
  final v = jsonDecode(
    File('test/vectors/objective_scoring.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  Set<String> strSet(dynamic l) => (l as List).cast<String>().toSet();
  List<Set<String>> keySets(dynamic l) =>
      [for (final k in l as List) strSet(k)];

  void cases(String name, void Function(Map<String, dynamic>) body) {
    group(name, () {
      for (final c in (v[name] as List).cast<Map<String, dynamic>>()) {
        test(c['name'], () => body(c));
      }
    });
  }

  test('vector file version matches engine', () {
    expect(v['version'], objectiveRulesVersion);
  });

  cases('single_answer', (c) {
    final r = scoreSingleAnswer(
        selected: c['selected'] as String?, correct: c['correct']);
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('multiple_answers', (c) {
    final r = scoreMultipleAnswers(
        selected: strSet(c['selected']), correct: strSet(c['correct']));
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('choice_blanks', (c) {
    final r = scoreChoiceBlanks(
        responses: (c['responses'] as List).cast<String?>(),
        keys: keySets(c['keys']));
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('typed_blanks', (c) {
    final r = scoreTypedBlanks(
        responses: (c['responses'] as List).cast<String?>(),
        keys: keySets(c['keys']));
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('reorder', (c) {
    final r = scoreReorder(
        response: (c['response'] as List).cast<String>(),
        key: (c['key'] as List).cast<String>());
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('highlight_incorrect_words', (c) {
    final r = scoreHighlightIncorrectWords(
        highlighted: (c['highlighted'] as List).cast<int>().toSet(),
        errorIndices: (c['errors'] as List).cast<int>().toSet());
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('write_from_dictation', (c) {
    final variants = <String, Set<String>>{
      for (final e in ((c['variants'] ?? {}) as Map).entries)
        e.key as String: strSet(e.value),
    };
    final r = scoreWriteFromDictation(
        response: c['response'],
        reference: c['reference'],
        acceptedVariants: variants);
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('write_from_dictation_ordered', (c) {
    final variants = <String, Set<String>>{
      for (final e in ((c['variants'] ?? {}) as Map).entries)
        e.key as String: strSet(e.value),
    };
    final r = scoreWriteFromDictationOrdered(
      response: c['response'],
      reference: c['reference'],
      acceptedVariants: variants,
    );
    expect(r.points, c['points']);
    expect(r.maxPoints, c['max']);
  });

  cases('answer_short_question', (c) {
    final r = scoreAnswerShortQuestion(
        transcript: c['transcript'],
        acceptedAnswers: (c['accepted'] as List).cast<String>(),
        distractors: (c['distractors'] as List).cast<String>());
    expect(r.points, c['points']);
  });
}
