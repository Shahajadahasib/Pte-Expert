import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../widgets/items/item_view.dart';
import 'exam_gateway.dart';
import 'exam_result_screen.dart';

/// Runs an exam attempt: one item at a time, timers, no feedback.
///
/// The gateway (device or server) is the authority. This screen only counts
/// down locally between calls and asks the gateway again when time runs out.
class ExamScreen extends StatefulWidget {
  const ExamScreen({super.key, required this.services, required this.initial});
  final AppServices services;
  final ExamView initial;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> with WidgetsBindingObserver {
  late ExamView _view = widget.initial;
  Timer? _ticker;
  Map<String, Object?> _response = {};
  bool _busy = false;
  bool _finishing = false;
  String? _networkError;

  AppServices get _svc => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadDraft();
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
    if (state != AppLifecycleState.resumed) _saveDraft();
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _loadDraft() {
    final seq = _view.currentSeq;
    _response = seq == null ? {} : _svc.examStore.loadDraft(seq) ?? {};
  }

  Future<void> _saveDraft() async {
    final seq = _view.currentSeq;
    if (seq != null) await _svc.examStore.saveDraft(seq, _response);
  }

  void _apply(ExamView next) {
    final moved = next.currentSeq != _view.currentSeq;
    _view = next;
    if (moved) {
      _svc.examStore.clearDraft();
      _loadDraft();
    }
    if (next.submitted) _finish();
  }

  Future<void> _tick() async {
    if (!mounted || _busy) return;
    if (_view.remainingAt(_svc.clock()) == Duration.zero) {
      await _autoSubmitDraft();
      await _refresh();
    } else {
      setState(() {});
    }
  }

  /// When the question (or section) time runs out, the answer typed so far is
  /// submitted, as in the real test. The server accepts it within its short
  /// grace window; otherwise the item is recorded as unanswered.
  Future<void> _autoSubmitDraft() async {
    final seq = _view.currentSeq;
    if (seq == null || _response.isEmpty || _busy) return;
    _busy = true;
    try {
      final next = await _svc.examGateway.submit(
        _view.attemptId,
        seq,
        _response,
      );
      if (mounted) setState(() => _apply(next));
    } on Object {
      // Rejected (too late) or offline: the refresh below shows the
      // authoritative state.
    } finally {
      _busy = false;
    }
  }

  Future<void> _refresh() async {
    if (_busy || _finishing) return;
    _busy = true;
    try {
      final next = await _svc.examGateway.refresh(_view.attemptId);
      if (!mounted) return;
      setState(() {
        _networkError = null;
        _apply(next);
      });
    } on Object {
      // Offline: keep showing the last state; the timer keeps running and the
      // server will enforce deadlines when we reconnect.
      if (mounted) setState(() => _networkError = 'Reconnecting…');
    } finally {
      _busy = false;
    }
  }

  Future<void> _next() async {
    final seq = _view.currentSeq;
    if (seq == null) return;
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
    _busy = true;
    try {
      final next = await _svc.examGateway.submit(
        _view.attemptId,
        seq,
        _response,
      );
      if (mounted) setState(() => _apply(next));
    } on ExamRejected {
      // e.g. the section expired while the dialog was open.
      _busy = false;
      await _refresh();
    } on Object {
      if (mounted) {
        setState(
          () => _networkError =
              'Your answer is saved on this device. Tap Next again when online.',
        );
      }
    } finally {
      _busy = false;
    }
  }

  void _finish() {
    if (_finishing) return;
    _finishing = true;
    _ticker?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              ExamResultScreen(services: _svc, attemptId: _view.attemptId),
        ),
      );
    });
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:'
      '${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final seq = _view.currentSeq;
    final item = _view.currentItem;
    final remaining = _view.remainingAt(_svc.clock());
    return PopScope(
      canPop: false, // there is no "back" in the exam
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            seq == null
                ? 'Submitting…'
                : 'Question ${seq + 1} of ${_view.totalItems}',
          ),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  _view.hasItemTimer
                      ? 'Question time ${_fmt(remaining)}'
                      : 'Time remaining ${_fmt(remaining)}',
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
                  if (_networkError != null)
                    MaterialBanner(
                      content: Text(_networkError!),
                      actions: const [SizedBox.shrink()],
                    ),
                  ItemView(
                    key: ValueKey('exam-item-$seq'),
                    item: item,
                    response: _response,
                    onChanged: (r) {
                      setState(() => _response = r);
                      _saveDraft();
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
