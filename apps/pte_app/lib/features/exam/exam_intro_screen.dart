import 'package:flutter/material.dart';

import '../../app/app.dart';
import 'exam_gateway.dart';
import 'exam_result_screen.dart';
import 'exam_screen.dart';

export 'exam_gateway.dart' show buildMiniMock;

class ExamIntroScreen extends StatefulWidget {
  const ExamIntroScreen({super.key, required this.services});
  final AppServices services;

  @override
  State<ExamIntroScreen> createState() => _ExamIntroScreenState();
}

class _ExamIntroScreenState extends State<ExamIntroScreen> {
  late final Future<(ExamView?, String?)> _state = _load();
  String? _error;
  bool _busy = false;

  ExamGateway get _gw => widget.services.examGateway;

  Future<(ExamView?, String?)> _load() async =>
      (await _gw.active(), await _gw.lastSubmittedAttemptId());

  Future<void> _run(Future<ExamView> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final view = await action();
      if (!mounted) return;
      _open(view);
    } on Object catch (e) {
      if (mounted) setState(() => _error = 'Could not start the exam: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _open(ExamView view) {
    final s = widget.services;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => view.submitted
            ? ExamResultScreen(services: s, attemptId: view.attemptId)
            : ExamScreen(services: s, initial: view),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Examination Mode')),
      body: FutureBuilder(
        future: _state,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final (active, lastId) = snap.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Mini mock: Summarize Written Text + Reading',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              const Text(
                '• Questions appear in exam order. You cannot go back.\n'
                '• Each part has its own timer. When it reaches zero, the '
                'part ends automatically.\n'
                '• There are no hints, answers or feedback until the end.\n'
                '• If the app closes, you can resume. The timer keeps running.',
              ),
              const SizedBox(height: 12),
              Text(
                miniMockSectionNote,
                key: const ValueKey('timing-note'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              if (active != null)
                FilledButton.icon(
                  key: const ValueKey('resume'),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Resume your exam'),
                  onPressed: _busy
                      ? null
                      : () => _run(() => _gw.refresh(active.attemptId)),
                )
              else
                FilledButton.icon(
                  key: const ValueKey('start'),
                  icon: const Icon(Icons.timer),
                  label: const Text('Start'),
                  onPressed: _busy ? null : () => _run(_gw.start),
                ),
              if (active == null && lastId != null)
                TextButton(
                  key: const ValueKey('last-result'),
                  onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => ExamResultScreen(
                        services: widget.services,
                        attemptId: lastId,
                      ),
                    ),
                  ),
                  child: const Text('View last result'),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
