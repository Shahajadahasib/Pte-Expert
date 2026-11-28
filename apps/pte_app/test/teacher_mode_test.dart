import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pte_app/features/teacher/practice_screen.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';

void main() {
  final items = loadSampleItems();

  testWidgets('MCSA: check gives score, explanation; retry resets', (
    tester,
  ) async {
    useTallScreen(tester);
    final item = items.firstWhere(
      (i) => i.type == TaskType.readingMultipleChoiceSingle,
    );
    await tester.pumpWidget(wrap(PracticeScreen(item: item)));
    await tester.tap(find.byKey(const ValueKey('option-A')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('check')));
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pumpAndSettle();
    expect(find.text('Score: 0 / 1'), findsOneWidget);
    expect(find.textContaining('Why A is wrong'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('retry')));
    await tester.tap(find.byKey(const ValueKey('retry')));
    await tester.pumpAndSettle();
    expect(find.textContaining('attempt 2'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('option-B')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('check')));
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pumpAndSettle();
    expect(find.text('Score: 1 / 1'), findsOneWidget);
  });

  testWidgets('MCMA explains negative marking', (tester) async {
    useTallScreen(tester);
    final item = items.firstWhere(
      (i) => i.type == TaskType.readingMultipleChoiceMultiple,
    );
    await tester.pumpWidget(wrap(PracticeScreen(item: item)));
    for (final o in ['A', 'B']) {
      await tester.tap(find.byKey(ValueKey('option-$o')));
      await tester.pump();
    }
    await tester.ensureVisible(find.byKey(const ValueKey('check')));
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pumpAndSettle();
    expect(find.text('Score: 0 / 3'), findsOneWidget);
    expect(find.textContaining('Each wrong option cancelled'), findsOneWidget);
  });

  testWidgets('SWT: word counter and Form feedback', (tester) async {
    useTallScreen(tester);
    final item = items.firstWhere(
      (i) => i.type == TaskType.summarizeWrittenText,
    );
    await tester.pumpWidget(wrap(PracticeScreen(item: item)));
    await tester.enterText(
      find.byKey(const ValueKey('writing-field')),
      'Scooters were promoted widely. They caused problems.',
    );
    await tester.pump();
    expect(find.text('Total Word Count: 7'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('check')));
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pumpAndSettle();
    expect(find.text('Form: 0 / 1'), findsOneWidget);
    expect(find.textContaining('more than one sentence'), findsOneWidget);
    expect(find.text('Model answer'), findsOneWidget);
  });
}
