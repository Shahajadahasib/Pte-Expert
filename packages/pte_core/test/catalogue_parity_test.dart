import 'dart:convert';
import 'dart:io';

import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

/// The committed catalogue vector must match task_specs.dart exactly.
/// The backend test suite checks spec.py against the same file.
void main() {
  final v =
      jsonDecode(File('test/vectors/task_catalogue.json').readAsStringSync())
          as Map<String, dynamic>;
  final tasks = (v['tasks'] as List).cast<Map<String, dynamic>>();

  test('catalogue covers every task type in official order', () {
    expect(tasks.map((t) => t['type']), TaskType.values.map((t) => t.name));
  });

  for (final t in tasks) {
    test('${t['type']} matches task_specs.dart', () {
      final type = TaskType.values.byName(t['type'] as String);
      final spec = taskSpecs[type]!;
      expect(spec.section.name, t['section']);
      expect(spec.scoring.name, t['scoring']);
      expect(spec.skills.map((s) => s.name).toList()..sort(), t['skills']);
      expect(spec.skillsProvenance.name, t['skills_provenance']);
      expect(itemTimeLimit(type)?.inSeconds, t['item_seconds']);
      expect(silenceRuleTasks.contains(type), t['silence_rule']);
      expect(
          [spec.itemsPerTest.min, spec.itemsPerTest.max], t['items_per_test']);
    });
  }

  test('2025-guide skill mappings that differ from older guides are pinned',
      () {
    // If Pearson publishes a new guide, these must be re-verified, not
    // silently changed.
    Set<String> skills(TaskType t) =>
        taskSpecs[t]!.skills.map((s) => s.name).toSet();
    expect(skills(TaskType.answerShortQuestion), {'listening'});
    expect(skills(TaskType.readingWritingFillInBlanks), {'reading'});
    expect(skills(TaskType.listeningFillInBlanks), {'listening'});
    for (final t in [
      TaskType.answerShortQuestion,
      TaskType.readingWritingFillInBlanks,
      TaskType.listeningFillInBlanks,
    ]) {
      expect(taskSpecs[t]!.skillsProvenance, Provenance.uncertain);
    }
  });
}
