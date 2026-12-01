import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/features/teacher/practice_list_screen.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';

void main() {
  test('groups cover all 22 scored types plus Personal Introduction once', () {
    final all = practiceGroups.values.expand((g) => g).toList();
    expect(all.toSet().length, all.length);
    expect(all.toSet(), TaskType.values.toSet());
    expect(
      all.where((t) => taskSpecs[t]!.scoring != ScoringKind.unscored).length,
      22,
    );
  });

  test('status is honest', () {
    expect(
      practiceStatus(TaskType.readAloud, 5),
      PracticeStatus.comingSoon,
    ); // no UI yet, even with items
    expect(
      practiceStatus(TaskType.readingMultipleChoiceSingle, 0),
      PracticeStatus.noQuestions,
    );
    expect(
      practiceStatus(TaskType.writeEssay, 1),
      PracticeStatus.formCheckOnly,
    );
    expect(
      practiceStatus(TaskType.reorderParagraphs, 1),
      PracticeStatus.available,
    );
  });

  testWidgets('list shows 4 groups, all types, and disables unbuilt ones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final s = await testServices(listening: true);
    await tester.pumpWidget(wrap(PracticeListScreen(services: s)));
    await tester.pumpAndSettle();
    for (final g in ['Speaking', 'Writing', 'Reading', 'Listening']) {
      expect(find.byKey(ValueKey('group-$g')), findsOneWidget);
    }
    for (final t in TaskType.values) {
      expect(find.byKey(ValueKey('type-${t.name}')), findsOneWidget);
    }
    final ra = tester.widget<ListTile>(
      find.byKey(const ValueKey('type-readAloud')),
    );
    expect(ra.enabled, isFalse);
    expect(find.byKey(const ValueKey('status-readAloud')), findsOneWidget);
    final mcs = tester.widget<ListTile>(
      find.byKey(const ValueKey('type-readingMultipleChoiceSingle')),
    );
    expect(mcs.enabled, isTrue);
    // Since FT2 the 8 listening types have screens; the 7 scored speaking
    // types (and PI) still have none and must say so.
    expect(find.text('Coming soon'), findsNWidgets(8)); // 7 scored + PI
    for (final t in practiceGroups['Listening']!) {
      final tile = tester.widget<ListTile>(
        find.byKey(ValueKey('type-${t.name}')),
      );
      expect(tile.enabled, isTrue, reason: t.name);
    }
  });

  testWidgets('writing feedback is labelled Form check only, with traits', (
    tester,
  ) async {
    useTallScreen(tester);
    final s = await testServices();
    await tester.pumpWidget(wrap(PracticeListScreen(services: s)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('type-writeEssay')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('writing-field')),
      'Short answer.',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('check')));
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('form-only-banner')), findsOneWidget);
    expect(find.textContaining('not a writing score'), findsOneWidget);
    // WE has 7 traits; 6 are explicitly not assessed.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('trait-status')),
        matching: find.textContaining('not assessed yet'),
      ),
      findsNWidgets(6),
    );
  });
}
