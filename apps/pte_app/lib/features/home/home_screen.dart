import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../exam/exam_intro_screen.dart';
import '../settings/settings_screen.dart';
import '../teacher/practice_list_screen.dart';

/// Disclaimer shown wherever scores appear. Required by the product rules.
const String unofficialScoreNotice =
    'Scores in this app are unofficial estimates from our own models. They are '
    'not Pearson scores and do not predict an official result.';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.services});
  final AppServices services;

  @override
  Widget build(BuildContext context) {
    void push(Widget w) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(
        title: const Text('PTE Expert'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => push(SettingsScreen(settings: services.settings)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ModeCard(
            key: const ValueKey('mode-exam'),
            icon: Icons.timer,
            title: 'Examination Mode',
            body:
                'A timed simulation in exam order. No hints, no feedback and '
                'no model answers until you submit.',
            onTap: () => push(ExamIntroScreen(services: services)),
          ),
          _ModeCard(
            key: const ValueKey('mode-teacher'),
            icon: Icons.school,
            title: 'Personal Teacher Mode',
            body:
                'Unlimited practice with instant feedback, explanations and '
                'model answers.',
            onTap: () => push(PracticeListScreen(services: services)),
          ),
          const SizedBox(height: 24),
          Text(
            unofficialScoreNotice,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'PTE and PTE Academic are trademarks of Pearson. This app is '
            'independent and not affiliated with or endorsed by Pearson.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Icon(icon, size: 36),
      title: Text(title, style: Theme.of(context).textTheme.titleLarge),
      subtitle: Text(body),
      onTap: onTap,
    ),
  );
}
