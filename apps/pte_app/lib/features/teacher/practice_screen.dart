import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import '../../widgets/items/item_view.dart';
import 'feedback_panel.dart';
import 'listening_feedback.dart';
import 'practice_history.dart';

/// Teacher Mode practice: answer, check, read feedback, retry. Attempts are
/// unlimited. Listening audio can be replayed, sped up or slowed down; the
/// transcript appears only after "Check".
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.item, this.services});
  final Item item;

  /// Audio and history. Optional so non-audio screens work without them.
  final AppServices? services;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  Map<String, Object?> _response = {};
  LocalScore? _score;
  int _attempt = 1;
  // Changing the key rebuilds stateful editors on retry.
  Key _viewKey = UniqueKey();

  PracticeHistory? get _history => widget.services?.history;

  void _check() {
    final score = scoreLocally(widget.item, _response);
    setState(() => _score = score);
    final obj = score.objective;
    final form = score.form;
    final points = obj?.points ?? form?.band;
    final max = obj?.maxPoints ?? form?.maxBand;
    if (points != null && max != null) {
      _history?.record(
        widget.item.id,
        PracticeAttempt(
          at: DateTime.now(),
          points: points,
          maxPoints: max,
          mistakes: mistakeLabels(widget.item, score, _response),
        ),
      );
    }
  }

  void _retry() => setState(() {
    _response = {};
    _score = null;
    _attempt++;
    _viewKey = UniqueKey();
  });

  @override
  Widget build(BuildContext context) {
    final past = _history?.attempts(widget.item.id) ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.item.spec.displayName} · attempt $_attempt'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (past.isNotEmpty && _score == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Previous results: '
                '${past.reversed.take(5).map((a) => '${a.points}/${a.maxPoints}').join(', ')}',
                key: const ValueKey('history-summary'),
              ),
            ),
          ItemView(
            key: _viewKey,
            item: widget.item,
            response: _response,
            onChanged: (r) => setState(() => _response = r),
            reveal: _score,
            audio: widget.services?.audio,
          ),
          const SizedBox(height: 16),
          if (_score == null)
            FilledButton(
              key: const ValueKey('check'),
              onPressed: _check,
              child: const Text('Check my answer'),
            )
          else ...[
            FeedbackPanel(
              item: widget.item,
              score: _score!,
              response: _response,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const ValueKey('retry'),
              onPressed: _retry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}
