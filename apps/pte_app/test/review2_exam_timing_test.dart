// Review 2, D-18: client behaviour under backgrounding, device-clock
// manipulation and network interruption. The server remains authoritative;
// these tests check the client never extends time or loses a frozen draft.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/app/app.dart';
import 'package:pte_app/features/exam/exam_gateway.dart';
import 'package:pte_app/features/exam/exam_screen.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';
import 'review1_regressions_test.dart' show FakeGateway;

void main() {
  late FakeClock clock;
  late FakeGateway gw;
  late AppServices svc;
  final swts = [
    for (var i = 0; i < 2; i++)
      loadSampleItems().firstWhere(
        (x) => x.type == TaskType.summarizeWrittenText,
      ),
  ];

  Future<void> open(WidgetTester tester) async {
    useTallScreen(tester);
    clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final base = await testServices(clock: clock);
    gw = FakeGateway(clock, swts);
    svc = AppServices(
      settings: base.settings,
      content: base.content,
      examStore: base.examStore,
      clock: () => clock.now,
      examGateway: gw,
    );
    await tester.pumpWidget(
      wrap(ExamScreen(services: svc, initial: gw.view())),
    );
    await tester.pumpAndSettle();
  }

  bool readOnly(WidgetTester tester) => tester
      .widget<TextField>(find.byKey(const ValueKey('writing-field')))
      .readOnly;

  String timer(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('timer'))).data!;

  testWidgets('backgrounding saves the draft; resuming after expiry freezes '
      'it and auto-submits exactly once', (tester) async {
    await open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('writing-field')),
      'Written before backgrounding.',
    );
    final binding = tester.binding;
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(svc.examStore.loadDraft(0), {
      'text': 'Written before backgrounding.',
    });
    clock.advance(const Duration(minutes: 11)); // longer than the item timer
    final refreshesBefore = gw.refreshCalls;
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(gw.refreshCalls, greaterThan(refreshesBefore));
    expect(gw.submitCalls, 1);
    expect(gw.submitted[0], {'text': 'Written before backgrounding.'});
  });

  testWidgets('device clock moved backwards: countdown never grows and the '
      'client re-syncs with the server', (tester) async {
    await open(tester);
    clock.advance(const Duration(minutes: 2));
    await tester.pump(const Duration(seconds: 1));
    final before = timer(tester);
    expect(before, contains('08:00'));
    final refreshes = gw.refreshCalls;
    // The server is unreachable, so only the client's own logic is tested
    // (the fake server shares this clock, unlike a real one).
    gw.offline = true;
    clock.advance(const Duration(minutes: -30)); // user sets the clock back
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(gw.refreshCalls, greaterThan(refreshes));
    expect(timer(tester), contains('08:00')); // frozen, never 38:00
  });

  test('ExamView ignores a backwards clock jump (elapsed clamped at zero)', () {
    final t0 = DateTime.utc(2026, 1, 1, 9);
    final v = ExamView(
      attemptId: 'a',
      submitted: false,
      totalItems: 1,
      currentSeq: 0,
      currentItem: null,
      sectionRemaining: const Duration(minutes: 5),
      itemRemaining: null,
      observedAt: t0,
    );
    expect(
      v.remainingAt(t0.subtract(const Duration(hours: 1))),
      const Duration(minutes: 5),
    );
    expect(v.remainingAt(t0.add(const Duration(minutes: 6))), Duration.zero);
  });

  testWidgets('network interruption: the draft survives; once online the same '
      'answer is submitted', (tester) async {
    await open(tester);
    await tester.enterText(
      find.byKey(const ValueKey('writing-field')),
      'Kept while offline.',
    );
    gw.offline = true;
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-next')));
    await tester.pumpAndSettle();
    expect(find.textContaining('saved on this device'), findsOneWidget);
    expect(svc.examStore.loadDraft(0), {'text': 'Kept while offline.'});
    expect(readOnly(tester), isFalse); // still in time: editable
    gw.offline = false;
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-next')));
    await tester.pumpAndSettle();
    expect(gw.submitted[0], {'text': 'Kept while offline.'});
    expect(find.text('Question 2 of 2'), findsOneWidget);
  });

  testWidgets('duplicate Next taps submit once', (tester) async {
    await open(tester);
    await tester.enterText(find.byKey(const ValueKey('writing-field')), 'x');
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-next')));
    await tester.tap(
      find.byKey(const ValueKey('confirm-next')),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(gw.submitCalls, 1);
  });
}
