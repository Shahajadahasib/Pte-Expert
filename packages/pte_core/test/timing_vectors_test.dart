import 'dart:convert';
import 'dart:io';

import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

/// Shared exam-timing vectors (also run by the Python backend engine).
void main() {
  final v = jsonDecode(File('test/vectors/exam_timing.json').readAsStringSync())
      as Map<String, dynamic>;
  final t0 = DateTime.utc(2026, 1, 1, 9);

  test('grace in vectors matches engine constant', () {
    expect(Duration(seconds: v['grace_seconds'] as int), submitGrace);
  });

  for (final sc in (v['scenarios'] as List).cast<Map<String, dynamic>>()) {
    test(sc['name'], () {
      final types = (sc['slots'] as List).cast<String>();
      final session = ExamSession(
        attemptId: 'v',
        slots: [
          for (var i = 0; i < types.length; i++)
            ExamSlot.forTask(
              seq: i,
              itemId: 'i$i',
              type: TaskType.values.byName(types[i]),
            ),
        ],
        sectionDurations: {
          for (final e in (sc['section_seconds'] as Map).entries)
            Section.values.byName(e.key as String): Duration(
              seconds: e.value as int,
            ),
        },
        grace: Duration(
          seconds: (sc['grace_seconds'] ?? v['grace_seconds']) as int,
        ),
      );
      for (final step in (sc['steps'] as List).cast<Map<String, dynamic>>()) {
        final now = t0.add(Duration(seconds: step['at'] as int));
        switch (step['op']) {
          case 'start':
            session.start(now);
          case 'submit':
            final ok = step['ok'] as bool;
            if (ok) {
              session.submitCurrent(step['seq'] as int, {'x': 1}, now);
            } else {
              expect(
                () => session.submitCurrent(step['seq'] as int, {'x': 1}, now),
                throwsA(isA<ExamRuleViolation>()),
              );
            }
          case 'check':
            session.enforceDeadlines(now);
            if (step.containsKey('current_seq')) {
              expect(session.current?.seq, step['current_seq'],
                  reason: '$step');
            }
            if (step.containsKey('status')) {
              expect(session.status.name, step['status'], reason: '$step');
            }
            if (step.containsKey('remaining')) {
              expect(
                session.remaining(now).inSeconds,
                step['remaining'],
                reason: '$step',
              );
            }
            if (step.containsKey('item_remaining')) {
              expect(
                session.remainingInItem(now)?.inSeconds,
                step['item_remaining'],
                reason: '$step',
              );
            }
            for (final s
                in (step['unanswered_includes'] as List? ?? const [])) {
              expect(session.unanswered, contains(s), reason: '$step');
            }
        }
      }
    });
  }
}
