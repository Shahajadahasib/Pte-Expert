import 'package:material_ui/material_ui.dart';
import 'package:pte_core/pte_core.dart';

import '../../app/app.dart';
import '../../content/item.dart';
import 'exam_result_screen.dart';
import 'exam_screen.dart';

/// Builds the demo mini mock from the items available on the device.
///
/// It is not a full-length test. Full mocks need audio tasks (Phase 2) and
/// the blueprint service (Phase 9). The section allowances here are demo
/// values: Part 1 is the 10 min SWT window, and Reading uses a shortened
/// 12 min.
ExamSession buildMiniMock(List<Item> items, String attemptId) {
  final ordered = [...items]
    ..sort((a, b) => a.type.index.compareTo(b.type.index));
  final usable = ordered
      .where(
        (i) =>
            i.type == TaskType.summarizeWrittenText ||
            i.spec.section == Section.reading,
      )
      .toList();
  return ExamSession(
    attemptId: attemptId,
    slots: [
      for (var i = 0; i < usable.length; i++)
        ExamSlot(
          seq: i,
          itemId: usable[i].id,
          type: usable[i].type,
          section: usable[i].spec.section,
        ),
    ],
    sectionDurations: const {
      Section.speakingWriting: Duration(minutes: 10),
      Section.reading: Duration(minutes: 12),
    },
  );
}

class ExamIntroScreen extends StatefulWidget {
  const ExamIntroScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<ExamIntroScreen> createState() => _ExamIntroScreenState();
}

class _ExamIntroScreenState extends State<ExamIntroScreen> {
  ExamSession? _saved;

  @override
  void initState() {
    super.initState();
    _saved = widget.services.examStore.load();
  }

  Future<void> _start() async {
    final s = widget.services;
    final items = await s.content.allItems();
    final session = buildMiniMock(
      items,
      'local-${s.clock().millisecondsSinceEpoch}',
    )..start(s.clock());
    await s.examStore.save(session);
    if (!mounted) return;
    _open(session);
  }

  void _open(ExamSession session) {
    final s = widget.services;
    final screen = session.status == ExamStatus.submitted
        ? ExamResultScreen(services: s, session: session)
        : ExamScreen(services: s, session: session);
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    return Scaffold(
      appBar: AppBar(title: const Text('Examination Mode')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Mini mock: Summarize Written Text + Reading',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            '• Questions appear in exam order. You cannot go back.\n'
            '• Each part has its own timer. When it reaches zero, the part '
            'ends automatically.\n'
            '• There are no hints, answers or feedback until the end.\n'
            '• If the app closes, you can resume. The timer keeps running.',
          ),
          const SizedBox(height: 24),
          if (saved != null && saved.status == ExamStatus.inProgress)
            FilledButton.icon(
              key: const ValueKey('resume'),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Resume your exam'),
              onPressed: () => _open(saved),
            )
          else
            FilledButton.icon(
              key: const ValueKey('start'),
              icon: const Icon(Icons.timer),
              label: const Text('Start'),
              onPressed: _start,
            ),
          if (saved != null && saved.status == ExamStatus.submitted)
            TextButton(
              onPressed: () => _open(saved),
              child: const Text('View last result'),
            ),
        ],
      ),
    );
  }
}
