import 'package:flutter/material.dart';
import 'package:pte_core/pte_core.dart';

import '../../app/app.dart';
import '../teacher/feedback_panel.dart';
import 'exam_gateway.dart';

/// Post-exam report.
///
/// Deliberately does **not** convert anything to the 10-90 scale. That needs
/// the calibrated model from Phase 8 (docs/03 §5).
class ExamResultScreen extends StatelessWidget {
  const ExamResultScreen({
    super.key,
    required this.services,
    required this.attemptId,
  });
  final AppServices services;
  final String attemptId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Exam report')),
      body: FutureBuilder<ExamReport>(
        future: services.examGateway.report(attemptId),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Could not load report: ${snap.error}'));
          }
          final report = snap.data;
          if (report == null) {
            return const Center(child: CircularProgressIndicator());
          }
          var points = 0, max = 0;
          for (final r in report.rows.where(
            (r) => !r.incomplete && !r.needsAiScoring,
          )) {
            points += r.points;
            max += r.maxPoints ?? 0;
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Objective points: $points / $max',
                key: const ValueKey('total'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text('Unanswered: ${report.unanswered}'),
              const SizedBox(height: 8),
              Text(report.notice, style: Theme.of(context).textTheme.bodySmall),
              const Divider(height: 32),
              for (final r in report.rows)
                ExpansionTile(
                  title: Text(
                    'Q${r.seq + 1}. ${taskSpecs[r.type]!.displayName}',
                  ),
                  subtitle: Text(
                    (r.audioInterrupted
                            ? 'Audio was interrupted; this result may not '
                                  'reflect your ability. '
                            : '') +
                        (!r.answered
                            ? 'Not answered'
                            : r.needsAiScoring
                            ? 'Answered (needs AI scoring, not connected yet)'
                            : r.incomplete
                            ? 'Form ${r.points} / ${r.maxPoints} '
                                  '(content scoring not available yet)'
                            : '${r.points} / ${r.maxPoints}'),
                    key: ValueKey('row-subtitle-${r.seq}'),
                  ),
                  children: [
                    if (r.item != null && r.localScore != null)
                      FeedbackPanel(
                        item: r.item!,
                        score: r.localScore!,
                        response: const {},
                      )
                    else if (r.item?.explanation?['summary'] != null)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(r.item!.explanation!['summary'] as String),
                      ),
                  ],
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                key: const ValueKey('new-exam'),
                onPressed: () async {
                  await services.examGateway.discard(attemptId);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }
}
