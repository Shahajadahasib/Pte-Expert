import 'dart:convert';
import 'dart:io';

import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

/// Shared Form-rule vectors (also run by the Python backend).
void main() {
  final v = jsonDecode(File('test/vectors/form_rules.json').readAsStringSync())
      as Map<String, dynamic>;

  test('vector version matches engine', () {
    expect(v['version'], formRulesVersion);
  });

  for (final c in (v['cases'] as List).cast<Map<String, dynamic>>()) {
    test(c['name'], () {
      final g = c['generate'] as Map<String, dynamic>?;
      final text = g == null
          ? c['text'] as String
          : List.filled(g['count'] as int, 'word').join(' ') +
              (g['suffix'] as String);
      if (c['task'] == 'count') {
        expect(wordCount(text), c['count']);
        return;
      }
      final r = switch (c['task']) {
        'swt' => summarizeWrittenTextForm(text),
        'we' => writeEssayForm(text),
        'sst' => summarizeSpokenTextForm(text),
        _ => throw StateError('unknown task ${c['task']}'),
      };
      expect(r.band, c['band']);
      if (c['issues'] != null) {
        expect(r.issues.map((e) => e.name).toList(), c['issues']);
      }
      if (c['warnings'] != null) {
        expect(r.warnings.map((e) => e.name).toList(), c['warnings']);
      }
    });
  }
}
