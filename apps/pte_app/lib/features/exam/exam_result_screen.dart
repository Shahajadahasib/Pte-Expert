import 'package:material_ui/material_ui.dart';
import 'package:pte_core/pte_core.dart';

import '../../app/app.dart';
import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import '../home/home_screen.dart';
import '../teacher/feedback_panel.dart';

/// Post-exam report.
///
/// Deliberately does **not** convert anything to the 10-90 scale. That needs
/// the calibrated model from Phase 8 (docs/03 §5). Until then we show raw
/// points per item, and the review with explanations.
class ExamResultScreen extends StatelessWidget {
  const ExamResultScreen({
    super.key,
    required this.services,
    required this.session,
  });
  final AppServices services;
  final ExamSession session;

  Future<List<(ExamSlot, Item?, LocalScore?)>> _score() async {
    final out = <(ExamSlot, Item?, LocalScore?)>[];
    for (final slot in session.slots) {
      final item = await services.content.byId(slot.itemId);
      final resp = session.responses[slot.seq];
      out.add((
        slot,
        item,
        item == null || resp == null ? null : scoreLocally(item, resp),
      ));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Exam report')),
      body: FutureBuilder(
        future: _score(),
        builder: (context, snap) {
          final rows = snap.data;
          if (rows == null) {
            return const Center(child: CircularProgressIndicator());
          }
          var points = 0, max = 0;
          for (final (_, _, sc) in rows) {
            if (sc?.objective != null) {
              points += sc!.objective!.points;
            }
          }
          for (final (_, item, _) in rows) {
            if (item != null &&
                item.answerKey != null &&
                item.answerKey!.isNotEmpty) {
              max += scoreLocally(item, const {}).objective?.maxPoints ?? 0;
            }
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Objective points: $points / $max',
                key: const ValueKey('total'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text('Unanswered: ${session.unanswered.length}'),
              const SizedBox(height: 8),
              Text(
                'No 10-90 estimate is shown yet. Score estimates need our '
                'calibration model, which is still being validated. '
                '$unofficialScoreNotice',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(height: 32),
              for (final (slot, item, sc) in rows)
                ExpansionTile(
                  title: Text(
                    'Q${slot.seq + 1}. '
                    '${taskSpecs[slot.type]!.displayName}',
                  ),
                  subtitle: Text(
                    sc == null
                        ? 'Not answered'
                        : sc.objective != null
                        ? '${sc.objective!.points} / ${sc.objective!.maxPoints}'
                        : 'Form ${sc.form!.band} / ${sc.form!.maxBand}',
                  ),
                  children: [
                    if (item != null && sc != null)
                      FeedbackPanel(
                        item: item,
                        score: sc,
                        response: session.responses[slot.seq]!,
                      ),
                  ],
                ),
              const SizedBox(height: 16),
              OutlinedButton(
                key: const ValueKey('new-exam'),
                onPressed: () async {
                  await services.examStore.clear();
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Close and clear this attempt'),
              ),
            ],
          );
        },
      ),
    );
  }
}
