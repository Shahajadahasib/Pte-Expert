import 'package:material_ui/material_ui.dart';

import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import '../../widgets/items/item_view.dart';
import 'feedback_panel.dart';

/// Teacher Mode practice: answer, check, read feedback, retry. Attempts are
/// unlimited.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key, required this.item});
  final Item item;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  Map<String, Object?> _response = {};
  LocalScore? _score;
  int _attempt = 1;
  // Changing the key rebuilds stateful editors on retry.
  Key _viewKey = UniqueKey();

  void _check() =>
      setState(() => _score = scoreLocally(widget.item, _response));

  void _retry() => setState(() {
    _response = {};
    _score = null;
    _attempt++;
    _viewKey = UniqueKey();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.item.spec.displayName} · attempt $_attempt'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ItemView(
            key: _viewKey,
            item: widget.item,
            response: _response,
            onChanged: (r) => setState(() => _response = r),
            reveal: _score,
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
