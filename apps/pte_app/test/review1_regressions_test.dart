import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/app/app.dart';
import 'package:pte_app/content/item.dart';
import 'package:pte_app/features/exam/exam_gateway.dart';
import 'package:pte_app/features/exam/exam_screen.dart';
import 'package:pte_app/widgets/items/item_view.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';

/// Regressions for ChatGPT Review 1.
void main() {
  group('R1: dropdown blanks are independent', () {
    // Two R&W FIB gaps whose option lists share a word.
    const item = Item(
      id: 'rwfib-r1',
      type: TaskType.readingWritingFillInBlanks,
      version: 1,
      topic: 't',
      content: {
        'segments': ['Prices ', ' and wages ', ' last year.'],
        'options': [
          ['rose', 'fell', 'stayed'],
          ['rose', 'fell', 'stayed'],
        ],
      },
      answerKey: {
        'blanks': [
          ['rose'],
          ['rose'],
        ],
      },
    );

    testWidgets('choosing the same word in two dropdowns keeps both', (
      tester,
    ) async {
      var response = <String, Object?>{};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ItemView(
                item: item,
                response: response,
                onChanged: (r) => setState(() => response = r),
              ),
            ),
          ),
        ),
      );
      for (final gap in [0, 1]) {
        await tester.tap(find.byKey(ValueKey('blank-$gap')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('rose').last);
        await tester.pumpAndSettle();
      }
      expect(response['blanks'], ['rose', 'rose']);
    });
  });

  group('R2: exam screen locks input and navigation', () {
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

    bool fieldReadOnly(WidgetTester tester) => tester
        .widget<TextField>(find.byKey(const ValueKey('writing-field')))
        .readOnly;

    bool nextEnabled(WidgetTester tester) =>
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('next')))
            .onPressed !=
        null;

    testWidgets('while a submission is in flight, input and Next are locked '
        'and no second submission starts', (tester) async {
      await open(tester);
      await tester.enterText(
        find.byKey(const ValueKey('writing-field')),
        'First answer.',
      );
      gw.hold = Completer<void>();
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirm-next')));
      await tester.pump();
      expect(fieldReadOnly(tester), isTrue);
      expect(nextEnabled(tester), isFalse);
      // Clock ticks during the pending submission must not start another.
      clock.advance(const Duration(minutes: 11));
      await tester.pump(const Duration(seconds: 2));
      expect(gw.submitCalls, 1);
      gw.hold!.complete();
      await tester.pumpAndSettle();
      expect(gw.submitted[0], {'text': 'First answer.'});
    });

    testWidgets('a Next dialog is dismissed when its question expires', (
      tester,
    ) async {
      await open(tester);
      await tester.enterText(
        find.byKey(const ValueKey('writing-field')),
        'Draft at expiry.',
      );
      await tester.tap(find.byKey(const ValueKey('next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('confirm-next')), findsOneWidget);
      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      // Auto-submitted once with the frozen draft; dialog gone.
      expect(find.byKey(const ValueKey('confirm-next')), findsNothing);
      expect(gw.submitCalls, 1);
      expect(gw.submitted[0], {'text': 'Draft at expiry.'});
      expect(find.text('Question 2 of 2'), findsOneWidget);
    });

    testWidgets('offline at expiry: the answer stays frozen (read-only)', (
      tester,
    ) async {
      await open(tester);
      await tester.enterText(
        find.byKey(const ValueKey('writing-field')),
        'Offline draft.',
      );
      gw.offline = true;
      clock.advance(const Duration(minutes: 10));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Question 1 of 2'), findsOneWidget);
      expect(fieldReadOnly(tester), isTrue);
      expect(nextEnabled(tester), isFalse);
    });
  });
}

/// Controllable gateway for exam-screen concurrency tests (R2).
class FakeGateway implements ExamGateway {
  FakeGateway(this.clock, this.items);
  final FakeClock clock;
  final List<Item> items;
  int seq = 0;
  int submitCalls = 0;
  int refreshCalls = 0;
  Completer<void>? hold; // when set, submit waits for it
  bool offline = false;
  final submitted = <int, Map<String, Object?>>{};
  late DateTime deadline = clock.now.add(const Duration(minutes: 10));

  ExamView view() => ExamView(
    attemptId: 'a',
    submitted: seq >= items.length,
    totalItems: items.length,
    currentSeq: seq >= items.length ? null : seq,
    currentItem: seq >= items.length ? null : items[seq].forExam(),
    sectionRemaining: deadline.isAfter(clock.now)
        ? deadline.difference(clock.now)
        : Duration.zero,
    itemRemaining: const Duration(minutes: 10),
    observedAt: clock.now,
  );

  @override
  Future<ExamView> submit(String id, int s, Map<String, Object?> r) async {
    submitCalls++;
    if (hold != null) await hold!.future;
    if (offline) throw Exception('offline');
    if (s != seq) throw ExamRejected('expected $seq, got $s');
    submitted[s] = r;
    seq++;
    deadline = clock.now.add(const Duration(minutes: 10));
    return view();
  }

  @override
  Future<ExamView> refresh(String id) async {
    refreshCalls++;
    if (offline) throw Exception('offline');
    return view();
  }

  @override
  Future<ExamView?> active() async => view();
  @override
  Future<String?> lastSubmittedAttemptId() async => null;
  @override
  Future<ExamView> start() async => view();
  @override
  Future<ExamView> finish(String id) async => view();
  @override
  Future<ExamReport> report(String id) async => const ExamReport([], '');
  @override
  Future<void> discard(String id) async {}
}
