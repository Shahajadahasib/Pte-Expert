import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:pte_app/app/app.dart';
import 'package:pte_app/features/exam/exam_intro_screen.dart';
import 'package:pte_app/features/exam/exam_screen.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';

void main() {
  layoutRegression();
  Future<void> startExam(WidgetTester tester, AppServices s) async {
    await tester.pumpWidget(wrap(ExamIntroScreen(services: s)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('start')));
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-next')));
    await tester.pumpAndSettle();
  }

  test('mini mock follows official task order', () {
    final session = buildMiniMock(loadSampleItems().reversed.toList(), 'x');
    final types = session.slots.map((s) => s.type.index).toList();
    expect(types, [...types]..sort());
    expect(session.slots.first.type, TaskType.summarizeWrittenText);
  });

  testWidgets('exam shows no feedback, no check button, no answers', (
    tester,
  ) async {
    useTallScreen(tester);
    final s = await testServices();
    await startExam(tester, s);
    expect(find.byType(ExamScreen), findsOneWidget);
    expect(find.text('Question 1 of 6'), findsOneWidget);
    expect(find.byKey(const ValueKey('check')), findsNothing);
    expect(find.text('Model answer'), findsNothing);
    // SWT -> type something, word count is shown (it is in the real test too)
    await tester.enterText(
      find.byKey(const ValueKey('writing-field')),
      'One two three four five.',
    );
    await tester.pump();
    expect(find.text('Total Word Count: 5'), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback')), findsNothing);
    await next(tester);
    expect(find.text('Question 2 of 6'), findsOneWidget);
    expect(find.byKey(const ValueKey('feedback')), findsNothing);
  });

  testWidgets('question timer expiry moves on automatically', (tester) async {
    useTallScreen(tester);
    final clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final s = await testServices(clock: clock);
    await startExam(tester, s);
    // SWT has its own 10-minute question timer.
    expect(find.text('Question time 10:00'), findsOneWidget);
    // Past the deadline plus the 5 s grace, with nothing typed.
    clock.advance(const Duration(minutes: 10, seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    // SWT expired unanswered -> first Reading item. The Reading clock (custom
    // 12:00) started when SWT expired, 6 s ago.
    expect(find.text('Question 2 of 6'), findsOneWidget);
    expect(find.text('Time remaining 11:54'), findsOneWidget);
    final saved = s.examStore.load()!;
    expect(saved.unanswered, contains(0));
  });

  testWidgets('typed draft is auto-submitted when the question time ends', (
    tester,
  ) async {
    useTallScreen(tester);
    final clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final s = await testServices(clock: clock);
    await startExam(tester, s);
    await tester.enterText(
      find.byKey(const ValueKey('writing-field')),
      'Scooters promised cleaner travel but need rules.',
    );
    await tester.pump();
    clock.advance(const Duration(minutes: 10));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 6'), findsOneWidget);
    final saved = s.examStore.load()!;
    expect(saved.responses[0], {
      'text': 'Scooters promised cleaner travel but need rules.',
    });
  });

  testWidgets('mini mock explains that section limits are custom', (
    tester,
  ) async {
    final s = await testServices();
    await tester.pumpWidget(wrap(ExamIntroScreen(services: s)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timing-note')), findsOneWidget);
    expect(find.textContaining('custom practice values'), findsOneWidget);
  });

  testWidgets('whole exam expires -> report without 10-90 estimate', (
    tester,
  ) async {
    useTallScreen(tester);
    final clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final s = await testServices(clock: clock);
    await startExam(tester, s);
    clock.advance(const Duration(hours: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Exam report'), findsOneWidget);
    expect(find.textContaining('No 10-90 estimate'), findsOneWidget);
    expect(find.text('Unanswered: 6'), findsOneWidget);
  });

  testWidgets('resume after app restart keeps position and draft', (
    tester,
  ) async {
    useTallScreen(tester);
    final clock = FakeClock(DateTime.utc(2026, 1, 1, 9));
    final s = await testServices(clock: clock);
    await startExam(tester, s);
    await next(tester); // skip SWT
    await next(tester); // skip R&W Fill in the Blanks
    // Answer the reading MCMA partially and "kill" the app.
    await tester.tap(find.byKey(const ValueKey('option-A')));
    await tester.pump();
    await tester.pumpWidget(const SizedBox()); // app torn down
    // New app instance with the same storage.
    final s2 = AppServices(
      settings: s.settings,
      content: s.content,
      examStore: s.examStore,
      clock: () => clock.now,
    );
    await tester.pumpWidget(wrap(ExamIntroScreen(services: s2)));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('resume')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('resume')));
    await tester.pumpAndSettle();
    expect(find.text('Question 3 of 6'), findsOneWidget);
    final cb = tester.widget<CheckboxListTile>(
      find.descendant(
        of: find.byKey(const ValueKey('option-A')),
        matching: find.byType(CheckboxListTile),
      ),
    );
    expect(cb.value, isTrue);
  });
}

void layoutRegression() {
  testWidgets('exam body is visible on a phone-sized screen (regression)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final s = await testServices();
    await tester.pumpWidget(wrap(ExamIntroScreen(services: s)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('start')));
    await tester.pumpAndSettle();
    // Fails if the bottom bar swallows the body (finder skips offstage).
    expect(find.byKey(const ValueKey('writing-field')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('next'))).height,
      lessThan(80),
    );
  });
}
