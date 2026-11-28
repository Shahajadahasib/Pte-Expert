import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pte_core/pte_core.dart';

import '../../app/app.dart';
import '../../content/item.dart';
import '../../widgets/items/item_view.dart';
import 'exam_result_screen.dart';

/// Runs an exam attempt: one item at a time, timers, no feedback.
class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, required this.services, required this.session});
  final AppServices services;
  final ExamSession session;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> with WidgetsBindingObserver {
  late final ExamSession _s = widget.session;
  Timer? _ticker;
  Item? _item;
  Map<String, Object?> _response = {};
  int? _loadedSeq;

  AppServices get _svc => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Persist when backgrounded. The OS may kill the app afterwards.
    if (state != AppLifecycleState.resumed) _persist();
  }

  Future<void> _persist() async {
    await _svc.examStore.save(_s);
    final c = _s.current;
    if (c != null) await _svc.examStore.saveDraft(c.seq, _response);
  }

  Future<void> _tick() async {
    if (_s.enforceDeadlines(_svc.clock())) {
      await _svc.examStore.clearDraft();
      await _svc.examStore.save(_s);
    }
    if (!mounted) return;
    if (_s.status == ExamStatus.submitted) return _finish();
    await _ensureItemLoaded();
    if (mounted) setState(() {});
  }

  Future<void> _ensureItemLoaded() async {
    final c = _s.current!;
    if (_loadedSeq == c.seq) return;
    final full = await _svc.content.byId(c.itemId);
    _loadedSeq = c.seq;
    // Remove keys/explanations from the object the widgets get.
    _item = full?.forExam();
    _response = _svc.examStore.loadDraft(c.seq) ?? {};
  }

  Future<void> _next() async {
    final c = _s.current;
    if (c == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to the next question?'),
        content: const Text('You will not be able to return to this one.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('confirm-next'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Next'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      _s.submitCurrent(c.seq, _response, _svc.clock());
    } on ExamRuleViolation {
      // The section expired while the dialog was open. The tick handles it.
    }
    await _svc.examStore.clearDraft();
    await _svc.examStore.save(_s);
    await _tick();
  }

  bool _finishing = false;
  void _finish() {
    if (_finishing) return;
    _finishing = true;
    _ticker?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ExamResultScreen(services: _svc, session: _s),
      ),
    );
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = _s.current;
    final item = _item;
    final remaining = _s.remainingInSection(_svc.clock());
    return PopScope(
      canPop: false, // there is no "back" in the exam
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            c == null
                ? 'Submitting…'
                : 'Question ${c.seq + 1} of ${_s.slots.length}',
          ),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Time remaining ${_fmt(remaining)}',
                  key: const ValueKey('timer'),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: remaining < const Duration(minutes: 1)
                        ? Theme.of(context).colorScheme.error
                        : null,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: item == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ItemView(
                    key: ValueKey('exam-item-${c?.seq}'),
                    item: item,
                    response: _response,
                    onChanged: (r) {
                      setState(() => _response = r);
                      _svc.examStore.saveDraft(c!.seq, r);
                    },
                  ),
                ],
              ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            // A Row keeps the bar at its intrinsic height. An unconstrained
            // Align would expand to the full screen and hide the question.
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FilledButton(
                  key: const ValueKey('next'),
                  onPressed: item == null ? null : _next,
                  child: const Text('Next'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
