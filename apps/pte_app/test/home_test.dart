import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pte_app/app/app.dart';

import 'helpers.dart';

void main() {
  testWidgets('home offers both modes and shows the unofficial notice', (
    tester,
  ) async {
    final s = await testServices();
    await tester.pumpWidget(PteApp(services: s));
    expect(find.byKey(const ValueKey('mode-exam')), findsOneWidget);
    expect(find.byKey(const ValueKey('mode-teacher')), findsOneWidget);
    expect(find.textContaining('not Pearson scores'), findsOneWidget);
    expect(find.textContaining('not affiliated'), findsOneWidget);
  });

  testWidgets('interface and explanation languages are independent', (
    tester,
  ) async {
    final s = await testServices();
    await s.settings.setUiLocale('hi');
    expect(s.settings.uiLocale, 'hi');
    expect(s.settings.explanationLocale, 'en');
    await s.settings.setExplanationLocale('ne');
    expect(s.settings.uiLocale, 'hi');
  });
}
