import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

void main() {
  final scored =
      taskSpecs.values.where((s) => s.scoring != ScoringKind.unscored).toList();

  test('there are exactly 22 scored task types', () {
    expect(scored.length, 22);
  });

  test('every TaskType has a spec', () {
    expect(taskSpecs.keys.toSet(), TaskType.values.toSet());
  });

  test('section sizes match Pearson: 9 / 5 / 8', () {
    int n(Section s) => scored.where((t) => t.section == s).length;
    expect(n(Section.speakingWriting), 9);
    expect(n(Section.reading), 5);
    expect(n(Section.listening), 8);
  });

  test('item count ranges can produce a 65-75 question test', () {
    final minSum = scored.fold<int>(0, (a, s) => a + s.itemsPerTest.min);
    final maxSum = scored.fold<int>(0, (a, s) => a + s.itemsPerTest.max);
    expect(minSum, lessThanOrEqualTo(questionsPerTest.max));
    expect(maxSum, greaterThanOrEqualTo(questionsPerTest.min));
  });

  test('published trait maxima', () {
    expect(taskSpecs[TaskType.repeatSentence]!.traitMax[Trait.content], 3);
    expect(taskSpecs[TaskType.writeEssay]!.traitMax, {
      Trait.content: 6,
      Trait.form: 2,
      Trait.developmentStructureCoherence: 6,
      Trait.grammar: 2,
      Trait.generalLinguisticRange: 6,
      Trait.vocabularyRange: 2,
      Trait.spelling: 2,
    });
    expect(taskSpecs[TaskType.summarizeWrittenText]!.traitMax[Trait.form], 1);
  });

  test('new 2025 tasks have published timings', () {
    final sgd = taskSpecs[TaskType.summarizeGroupDiscussion]!;
    expect(sgd.prepTime!.duration, const Duration(seconds: 10));
    expect(sgd.responseTime!.duration, const Duration(minutes: 2));
    final rts = taskSpecs[TaskType.respondToSituation]!;
    expect(rts.prepTime!.duration, const Duration(seconds: 10));
    expect(rts.responseTime!.duration, const Duration(seconds: 40));
  });

  test('human content review list matches the Score Guide', () {
    expect(
        taskSpecs.values
            .where((s) => s.humanContentReview)
            .map((s) => s.type)
            .toSet(),
        {
          TaskType.describeImage,
          TaskType.retellLecture,
          TaskType.respondToSituation,
          TaskType.summarizeGroupDiscussion,
          TaskType.summarizeWrittenText,
          TaskType.writeEssay,
          TaskType.summarizeSpokenText,
        });
  });

  test('uncertain facts are flagged, not hidden', () {
    expect(taskSpecs[TaskType.readAloud]!.responseTime!.provenance,
        Provenance.experimental);
    expect(taskSpecs[TaskType.answerShortQuestion]!.skillsProvenance,
        Provenance.uncertain);
  });
}
