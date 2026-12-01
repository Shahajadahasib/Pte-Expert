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

  /// Exactly one submission (manual Next or auto-submit) may be in flight.
  bool _submitting = false;

  /// The question whose "Next?" dialog is open, if any.
  int? _dialogSeq;

  /// True once the current question's local countdown reached zero. The
  /// answer is frozen from then on (Review 1, R2).
  bool get _expiredLocally => _remaining() == Duration.zero;

  /// Lowest countdown shown for the current server view. Between server
  /// responses the countdown can only go down, even if the device clock is
  /// moved backwards (Review 2, D-18). A new server view resets it.
  Duration? _lowest;

  Duration _remaining() {
    final r = _view.remainingAt(_svc.clock());
    final low = _lowest;
    return _lowest = (low != null && low < r) ? low : r;
  }

  /// Input and navigation are locked while submitting, after expiry, or
  /// while leaving the exam.
  bool get _locked => _submitting || _finishing || _expiredLocally;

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
    _lowest = null;
    if (moved) {
      _svc.examStore.clearDraft();
      _loadDraft();
      _closeStaleDialog();
    }
    if (next.submitted) _finish();
  }

  /// A "Next?" dialog belongs to one question. If that question has closed
  /// (expired or auto-submitted), the dialog is dismissed.
  void _closeStaleDialog() {
    if (_dialogSeq != null &&
        (_dialogSeq != _view.currentSeq || _expiredLocally) &&
        mounted) {
      _dialogSeq = null;
      Navigator.of(context, rootNavigator: true).pop(false);
    }
  }

  Future<void> _tick() async {
    if (!mounted || _busy || _submitting) return;
    if (_svc.clock().isBefore(_view.observedAt)) {
      // The device clock moved backwards: re-sync with the server instead of
      // trusting the local countdown.
      await _refresh();
      return;
    }
    if (_remaining() == Duration.zero) {
      _closeStaleDialog();
      await _autoSubmitDraft();
      await _refresh();
    } else {
      setState(() {});
    }
  }

  /// When the question (or section) time runs out, the answer typed so far is
  /// submitted, as in the real test. The server accepts it within its short
  /// grace window; otherwise the item is recorded as unanswered.
  ///
  /// An empty draft is not submitted: "unanswered" is the same outcome, and
  /// sending an empty answer would only add a request.
  ///
  /// Limitation: the server accepts an answer up to 5 s after its deadline
  /// (D-18). The client freezes input at its own countdown, derived from the
  /// server's remaining time at the last response, so the frozen answer can
  /// differ from the server deadline by up to the network latency of that
  /// response. The grace cannot prove the answer was final before the
  /// deadline; it only bounds the difference.
  Future<void> _autoSubmitDraft() async {
    final seq = _view.currentSeq;
    if (seq == null || _response.isEmpty || _submitting) return;
    final frozen = Map<String, Object?>.unmodifiable(_response);
    await _submit(seq, frozen);
  }

  /// The single submission path (manual or automatic).
  Future<void> _submit(int seq, Map<String, Object?> answer) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final next = await _svc.examGateway.submit(_view.attemptId, seq, answer);
      if (mounted) setState(() => _apply(next));
    } on ExamRejected {
      // Too late or out of order: the refresh shows the authoritative state.
    } on Object {
      if (mounted) {
        setState(
          () => _networkError =
              'Your answer is saved on this device. Tap Next again when online.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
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
      // Keep a more specific message (e.g. "answer saved") if one is shown.
      if (mounted) setState(() => _networkError ??= 'Reconnecting…');
    } finally {
      _busy = false;
    }
  }

  Future<void> _next() async {
    final seq = _view.currentSeq;
    if (seq == null || _locked) return;
    _dialogSeq = seq;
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
    if (_dialogSeq == seq) _dialogSeq = null;
    // Ignore a confirmation that no longer applies to the current question.
    if (ok != true || !mounted || _view.currentSeq != seq || _locked) return;
    await _submit(seq, Map<String, Object?>.unmodifiable(_response));
    if (mounted && _view.currentSeq == seq) await _refresh();
  }

  /// D-07: the interruption is recorded with the answer (and so reaches the
  /// report) even if the candidate answers nothing; no replay is offered.
  void _onAudioInterrupted() {
    if (_response[audioInterruptedKey] == true) return;
    setState(() => _response = {..._response, audioInterruptedKey: true});
    _saveDraft();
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
    final remaining = _remaining();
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
                    readOnly: _locked,
                    response: _response,
                    audio: _svc.audio,
                    examAudio: true,
                    onAudioInterrupted: _onAudioInterrupted,
                    onChanged: (r) {
                      // Keep the interruption flag when the answer changes.
                      final flagged = _response[audioInterruptedKey] == true;
                      setState(
                        () => _response = {
                          ...r,
                          if (flagged) audioInterruptedKey: true,
                        },
                      );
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
                  onPressed: item == null || _locked ? null : _next,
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
