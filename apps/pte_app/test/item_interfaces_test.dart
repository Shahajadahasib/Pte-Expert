import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pte_app/features/teacher/practice_screen.dart';
import 'package:pte_core/pte_core.dart';

import 'helpers.dart';

/// Phase 1.5 task 7: Re-order two-panel and Reading FIB drag-and-drop.
void main() {
  final items = loadSampleItems();
  final ro = items.firstWhere((i) => i.type == TaskType.reorderParagraphs);
  final fib = items.firstWhere((i) => i.type == TaskType.readingFillInBlanks);

  Future<void> check(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('check')));
    await tester.tap(find.byKey(const ValueKey('check')));
    await tester.pumpAndSettle();
  }

  group('Re-order Paragraphs (two panels)', () {
    testWidgets('starts with everything in Source and nothing placed', (
      tester,
    ) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: ro)));
      for (final id in ro.shuffled) {
        expect(find.byKey(ValueKey('ro-source-$id')), findsOneWidget);
      }
      expect(find.text('Tap or drag boxes here, in order.'), findsOneWidget);
    });

    testWidgets('tap to place in key order scores full marks', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: ro)));
      for (final id in ['P1', 'P2', 'P3', 'P4']) {
        await tester.tap(find.byKey(ValueKey('ro-source-$id')));
        await tester.pump();
      }
      expect(find.text('All boxes placed.'), findsOneWidget);
      await check(tester);
      expect(find.text('Score: 3 / 3'), findsOneWidget);
    });

    testWidgets('move up / remove / partial placement', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: ro)));
      for (final id in ['P2', 'P1', 'P3']) {
        await tester.tap(find.byKey(ValueKey('ro-source-$id')));
        await tester.pump();
      }
      // P2 P1 P3 -> move P1 up -> P1 P2 P3
      await tester.tap(find.byKey(const ValueKey('ro-up-P1')));
      await tester.pump();
      // remove P3 -> P1 P2, P3 back in Source
      await tester.tap(find.byKey(const ValueKey('ro-remove-P3')));
      await tester.pump();
      expect(find.byKey(const ValueKey('ro-source-P3')), findsOneWidget);
      await check(tester);
      // Only P1>P2 placed and correct; 3 pairs possible.
      expect(find.text('Score: 1 / 3'), findsOneWidget);
    });

    testWidgets('long-press drag from Source to Your order', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: ro)));
      final from = tester.getCenter(find.byKey(const ValueKey('ro-source-P1')));
      final to = tester.getCenter(find.byKey(const ValueKey('ro-target')));
      final g = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 700));
      await g.moveTo(to);
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('ro-source-P1')), findsNothing);
      expect(find.byKey(const ValueKey('ro-remove-P1')), findsOneWidget);
    });
  });

  group('Reading FIB (drag and drop)', () {
    testWidgets('tap word then gap; tap filled gap to clear', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: fib)));
      await tester.tap(find.byKey(const ValueKey('bank-obtain')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gap-0')));
      await tester.pump();
      expect(find.byKey(const ValueKey('bank-obtain')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('gap-0')));
      await tester.pump();
      expect(find.byKey(const ValueKey('bank-obtain')), findsOneWidget);
    });

    testWidgets('drag words into gaps; full marks', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: fib)));
      final answers = ['obtain', 'risky', 'bridge'];
      for (var i = 0; i < answers.length; i++) {
        final from = tester.getCenter(
          find.byKey(ValueKey('bank-${answers[i]}')),
        );
        final to = tester.getCenter(find.byKey(ValueKey('gap-$i')));
        final g = await tester.startGesture(from);
        await tester.pump(const Duration(milliseconds: 700));
        await g.moveTo(to);
        await tester.pump();
        await g.up();
        await tester.pumpAndSettle();
      }
      await check(tester);
      expect(find.text('Score: 3 / 3'), findsOneWidget);
    });

    testWidgets('placing a used word in another gap swaps them', (
      tester,
    ) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: fib)));
      for (final (w, g) in [('obtain', 0), ('risky', 1)]) {
        await tester.tap(find.byKey(ValueKey('bank-$w')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('gap-$g')));
        await tester.pump();
      }
      // Drag "obtain" from the bank is impossible now (used); instead select
      // a fresh word and drop it on gap 1: "risky" returns to the bank.
      await tester.tap(find.byKey(const ValueKey('bank-widen')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('gap-1')));
      await tester.pump();
      expect(find.byKey(const ValueKey('bank-risky')), findsOneWidget);
      expect(find.byKey(const ValueKey('bank-widen')), findsNothing);
    });

    testWidgets('after Check, the item is locked', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(PracticeScreen(item: fib)));
      await check(tester);
      expect(find.text('Score: 0 / 3'), findsOneWidget);
      expect(find.byType(LongPressDraggable<String>), findsNothing);
    });
  });
}
