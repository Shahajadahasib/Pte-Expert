import 'package:material_ui/material_ui.dart';

import '../../app/settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Picker<String>(
              label: 'Interface language',
              value: settings.uiLocale,
              values: AppSettings.supportedUiLocales,
              onChanged: settings.setUiLocale,
            ),
            _Picker<String>(
              label: 'Explanation language',
              value: settings.explanationLocale,
              values: AppSettings.supportedExplanationLocales,
              onChanged: settings.setExplanationLocale,
            ),
            _Picker<PronunciationVariety>(
              label: 'Pronunciation model',
              value: settings.pronunciationVariety,
              values: PronunciationVariety.values,
              display: (v) => switch (v) {
                PronunciationVariety.enUS => 'American English',
                PronunciationVariety.enGB => 'British English (limited detail)',
                PronunciationVariety.enAU =>
                  'Australian English (limited detail)',
              },
              onChanged: settings.setPronunciationVariety,
            ),
            const SizedBox(height: 16),
            Text(
              'Questions and answers always stay in English. Only the app '
              'interface and the teaching explanations use your languages. '
              'Translations are not included in this build yet.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Picker<T> extends StatelessWidget {
  const _Picker({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
    this.display,
  });
  final String label;
  final T value;
  final List<T> values;
  final Future<void> Function(T) onChanged;
  final String Function(T)? display;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(label),
    trailing: DropdownButton<T>(
      value: value,
      items: [
        for (final v in values)
          DropdownMenuItem(
            value: v,
            child: Text(display?.call(v) ?? v.toString()),
          ),
      ],
      onChanged: (v) => v == null ? null : onChanged(v),
    ),
  );
}
