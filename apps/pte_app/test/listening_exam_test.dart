// FT2-D: listening in Examination Mode (local mock + exam screen).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/app/app.dart';
import 'package:pte_app/audio/audio_service.dart';
import 'package:pte_app/audio/audio_types.dart';
import 'package:pte_app/features/exam/exam_gateway.dart';
import 'package:pte_app/features/exam/exam_screen.dart';
import 'package:pte_core/pte_core.dart';

import 'audio/fakes.dart';
import 'helpers.dart';
import 'review1_regressions_test.dart' show FakeGateway;

void main() {
  test('mini mock adds one item per listening type, in official order, in a '
      'listening section', () {
    final s = buildMiniMock(
      [...loadSampleItems(), ...loadListeningItems()],
      'a',
    );
    final listening = s.slots.where((x) => x.section == Section.listening);
    expect(listening.map((x) => x.type).toList(), [
      TaskType.summarizeSpokenText,
      TaskType.listeningMultipleChoiceMultiple,
      TaskType.listeningFillInBlanks,
      TaskType.highlightCorrectSummary,
      TaskType.listeningMultipleChoiceSingle,
      TaskType.selectMissingWord,
      TaskType.highlightIncorrectWords,
      TaskType.writeFromDictation,
    ]);
    // SST keeps its own 10-minute question timer inside the section.
    expect(listening.first.itemLimit, const Duration(minutes: 10));
    expect(s.slots.last.section, Section.listening);
  });

  test('local report: flag-only answer is unanswered but flagged; an answered '
      'interrupted item is scored and flagged', () async {
    final clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final svc = await testServices(clock: clock, listening: true);
    final gw = svc.examGateway;
    var v = await gw.start();
    // Skip to the listening section by answering in order.
    while (v.currentItem!.spec.section != Section.listening) {
      v = await gw.submit(v.attemptId, v.currentSeq!, const {});
    }
    // SST
    v = await gw.submit(v.attemptId, v.currentSeq!, {
      audioInterruptedKey: true,
    });
    // MCMA, answered correctly despite an interruption
    final mcma = loadListeningItems().firstWhere(
      (i) => i.type == TaskType.listeningMultipleChoiceMultiple,
    );
    v = await gw.submit(v.attemptId, v.currentSeq!, {
      'selected': mcma.answerKey!['correct'],
      audioInterruptedKey: true,
    });
    await gw.finish(v.attemptId);
    final rows = (await gw.report(v.attemptId)).rows
        .where((r) => r.type.index >= TaskType.summarizeSpokenText.index)
        .toList();
    final sst = rows.firstWhere((r) => r.type == TaskType.summarizeSpokenText);
    expect(sst.answered, isFalse);
    expect(sst.audioInterrupted, isTrue);
    final m = rows.firstWhere(
      (r) => r.type == TaskType.listeningMultipleChoiceMultiple,
    );
    expect(m.answered, isTrue);
    expect(m.points, m.maxPoints);
    expect(m.audioInterrupted, isTrue);
  });

  testWidgets('exam screen: listening item autoplays with no controls; an '
      'interruption is sent with the answer', (tester) async {
    useTallScreen(tester);
    final clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final base = await testServices(clock: clock);
    final backends = <FakeBackend>[];
    final system = StreamController<AudioSystemEvent>.broadcast(sync: true);
    final wfd = loadListeningItems()
        .where((i) => i.type == TaskType.writeFromDictation)
        .take(2)
        .toList();
    final gw = FakeGateway(clock, wfd);
    final svc = AppServices(
      settings: base.settings,
      content: base.content,
      examStore: base.examStore,
      clock: () => clock.now,
      examGateway: gw,
      audio: AudioService(
        backendFactory: () {
          final b = FakeBackend();
          backends.add(b);
          return b;
        },
        resolver: FakeResolver(),
        systemEvents: system.stream,
        observeLifecycle: false,
      ),
    );
    await tester.pumpWidget(wrap(ExamScreen(services: svc, initial: gw.view())));
    await tester.pump();
    await tester.pump();
    expect(find.text('Playing'), findsOneWidget);
    for (final k in ['audio-play', 'audio-replay', 'audio-seek', 'transcript']) {
      expect(find.byKey(ValueKey(k)), findsNothing, reason: k);
    }
    system.add(AudioSystemEvent.interruptionBegan);
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('dictation-field')), 'x y');
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-next')));
    await tester.pumpAndSettle();
    expect(gw.submitted[0], {'text': 'x y', audioInterruptedKey: true});
    // Leaving the question stopped its audio; the next one starts fresh.
    expect(backends.first.playing, isFalse);
    // Disposal finishes on root-zone futures; let real async time pass.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(backends.first.disposed, isTrue);
    expect(backends.length, 2);
  });
}
