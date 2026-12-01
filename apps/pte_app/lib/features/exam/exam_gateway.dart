import 'package:pte_core/pte_core.dart';

import '../../content/content_repository.dart';
import '../../content/item.dart';
import '../../scoring/item_scorer.dart';
import 'exam_store.dart';

/// What the exam screen needs to render at a given moment.
class ExamView {
  const ExamView({
    required this.attemptId,
    required this.submitted,
    required this.totalItems,
    required this.currentSeq,
    required this.currentItem,
    required this.sectionRemaining,
    required this.observedAt,
    this.itemRemaining,
  });

  final String attemptId;
  final bool submitted;
  final int totalItems;
  final int? currentSeq;

  /// Exam-safe item (no answer key, model answer or explanation).
  final Item? currentItem;

  /// Time left until the current item closes (the earlier of its own timer
  /// and the section deadline) when this view was produced.
  final Duration sectionRemaining;

  /// Time left on the current question's own timer (SWT/WE/SST), or null when
  /// the item is only section-timed.
  final Duration? itemRemaining;

  bool get hasItemTimer => itemRemaining != null;

  /// Local time when this view was produced. Used to count down between
  /// server round trips.
  final DateTime observedAt;

  /// If the device clock moves backwards, elapsed time is taken as zero so
  /// the countdown can never grow (Review 2, D-18: clock manipulation). The
  /// server ignores client time entirely.
  Duration remainingAt(DateTime now) {
    var elapsed = now.difference(observedAt);
    if (elapsed.isNegative) elapsed = Duration.zero;
    final left = sectionRemaining - elapsed;
    return left.isNegative ? Duration.zero : left;
  }
}

class ReportRow {
  const ReportRow({
    required this.seq,
    required this.type,
    required this.answered,
    required this.points,
    required this.maxPoints,
    required this.incomplete,
    this.item,
    this.localScore,
    this.needsAiScoring = false,
    this.audioInterrupted = false,
  });
  final int seq;
  final TaskType type;
  final bool answered;
  final int points;
  final int? maxPoints;

  /// True when only part of the item could be scored (e.g. SWT Form only).
  final bool incomplete;

  /// Full item with explanation. Review is allowed after the exam.
  final Item? item;
  final LocalScore? localScore;

  /// Answered, but the task needs AI scoring that is not connected yet.
  /// Must never be displayed as a score of 0.
  final bool needsAiScoring;

  /// The prompt audio was interrupted (call, other app, headphones removed,
  /// backgrounding, playback error). The result may not reflect the
  /// candidate's ability (D-07).
  final bool audioInterrupted;
}

/// Response key for the exam audio-interruption flag. Metadata, not an
/// answer: a response with only this key counts as unanswered.
const String audioInterruptedKey = 'audio_interrupted';

/// True when [r] contains an actual answer (not only metadata).
bool hasAnswer(Map<String, Object?>? r) =>
    r != null && r.keys.any((k) => k != audioInterruptedKey);

class ExamReport {
  const ExamReport(this.rows, this.notice);
  final List<ReportRow> rows;
  final String notice;
  int get unanswered => rows.where((r) => !r.answered).length;
}

/// The rule violation was reported by the authority (local engine or server).
class ExamRejected implements Exception {
  ExamRejected(this.message);
  final String message;
  @override
  String toString() => 'ExamRejected: $message';
}

/// Where the exam runs. [LocalExamGateway] runs offline on the device, and
/// `ApiExamGateway` makes the server the authority (docs/02 §5). The screens
/// work the same with either.
abstract interface class ExamGateway {
  /// The in-progress attempt, if any (for "Resume").
  Future<ExamView?> active();

  /// The last finished attempt, if it is still stored, so its report can be shown.
  Future<String?> lastSubmittedAttemptId();
  Future<ExamView> start();
  Future<ExamView> refresh(String attemptId);
  Future<ExamView> submit(String attemptId, int seq, Map<String, Object?> r);
  Future<ExamView> finish(String attemptId);
  Future<ExamReport> report(String attemptId);
  Future<void> discard(String attemptId);
}

/// Offline implementation on top of `pte_core`'s [ExamSession].
class LocalExamGateway implements ExamGateway {
  LocalExamGateway({
    required this.content,
    required this.store,
    required this.clock,
  });

  final ContentRepository content;
  final ExamStore store;
  final DateTime Function() clock;

  static const _notice =
      'No 10-90 estimate is shown yet. Score estimates need our calibration '
      'model, which is still being validated. Scores in this app are '
      'unofficial and are not Pearson scores.';

  Future<ExamView> _view(ExamSession s) async {
    final c = s.current;
    final item = c == null ? null : await content.byId(c.itemId);
    return ExamView(
      attemptId: s.attemptId,
      submitted: s.status == ExamStatus.submitted,
      totalItems: s.slots.length,
      currentSeq: c?.seq,
      currentItem: item?.forExam(),
      sectionRemaining: s.remaining(clock()),
      itemRemaining: s.remainingInItem(clock()),
      observedAt: clock(),
    );
  }

  ExamSession _load(String attemptId) {
    final s = store.load();
    if (s == null || s.attemptId != attemptId) {
      throw ExamRejected('attempt not found');
    }
    return s;
  }

  @override
  Future<ExamView?> active() async {
    final s = store.load();
    if (s == null) return null;
    if (s.enforceDeadlines(clock())) await store.save(s);
    return s.status == ExamStatus.inProgress ? _view(s) : null;
  }

  @override
  Future<String?> lastSubmittedAttemptId() async {
    final s = store.load();
    return s != null && s.status == ExamStatus.submitted ? s.attemptId : null;
  }

  @override
  Future<ExamView> start() async {
    final s = buildMiniMock(
      await content.allItems(),
      'local-${clock().millisecondsSinceEpoch}',
    )..start(clock());
    await store.save(s);
    return _view(s);
  }

  @override
  Future<ExamView> refresh(String attemptId) async {
    final s = _load(attemptId);
    if (s.enforceDeadlines(clock())) {
      await store.clearDraft();
      await store.save(s);
    }
    return _view(s);
  }

  @override
  Future<ExamView> submit(
    String attemptId,
    int seq,
    Map<String, Object?> r,
  ) async {
    final s = _load(attemptId);
    try {
      s.submitCurrent(seq, r, clock());
    } on ExamRuleViolation catch (e) {
      await store.save(s);
      throw ExamRejected(e.message);
    } finally {
      await store.clearDraft();
    }
    await store.save(s);
    return _view(s);
  }

  @override
  Future<ExamView> finish(String attemptId) async {
    final s = _load(attemptId)..finish();
    await store.save(s);
    return _view(s);
  }

  @override
  Future<ExamReport> report(String attemptId) async {
    final s = _load(attemptId);
    final rows = <ReportRow>[];
    for (final slot in s.slots) {
      final item = await content.byId(slot.itemId);
      final resp = s.responses[slot.seq];
      final answered = hasAnswer(resp);
      final sc = item == null || !answered ? null : scoreLocally(item, resp!);
      final maxPts = item == null
          ? null
          : sc?.objective?.maxPoints ?? sc?.form?.maxBand ?? _emptyMax(item);
      rows.add(
        ReportRow(
          seq: slot.seq,
          type: slot.type,
          answered: answered,
          points: sc?.objective?.points ?? sc?.form?.band ?? 0,
          maxPoints: maxPts,
          incomplete: sc?.form != null,
          item: item,
          localScore: sc,
          audioInterrupted: resp?[audioInterruptedKey] == true,
        ),
      );
    }
    return ExamReport(rows, _notice);
  }

  int? _emptyMax(Item item) {
    try {
      final sc = scoreLocally(item, const {});
      return sc.objective?.maxPoints ?? sc.form?.maxBand;
    } on Object {
      return null;
    }
  }

  @override
  Future<void> discard(String attemptId) => store.clear();
}

/// Builds the mini mock from the items available on the device.
///
/// It is not a full-length test. Question timers follow Pearson (SWT gets its
/// own 10-minute timer via [ExamSlot.forTask]). **Section limits are custom
/// practice values** ([miniMockSectionNote]): Pearson publishes only
/// approximate section ranges.
ExamSession buildMiniMock(List<Item> items, String attemptId) {
  // Official order, then id: List.sort is not stable, so the id makes the
  // choice of items deterministic.
  final ordered = [...items]
    ..sort((a, b) {
      final t = a.type.index.compareTo(b.type.index);
      return t != 0 ? t : a.id.compareTo(b.id);
    });
  // Listening: one item per type (the rest stay for practice).
  final listeningSeen = <TaskType>{};
  final usable = ordered
      .where(
        (i) =>
            i.type == TaskType.summarizeWrittenText ||
            i.spec.section == Section.reading ||
            (i.spec.section == Section.listening && listeningSeen.add(i.type)),
      )
      .toList();
  return ExamSession(
    attemptId: attemptId,
    slots: [
      for (var i = 0; i < usable.length; i++)
        ExamSlot.forTask(seq: i, itemId: usable[i].id, type: usable[i].type),
    ],
    sectionDurations: const {
      Section.speakingWriting: Duration(minutes: 10),
      Section.reading: Duration(minutes: 12),
      Section.listening: Duration(minutes: 25),
    },
  );
}

/// Shown wherever mini-mock timing appears (TD-03).
const String miniMockSectionNote =
    'Section time limits in this mini mock are custom practice values '
    '(Pearson publishes only approximate section ranges): Listening 25 min '
    'for 8 questions. Question timers '
    'follow Pearson: Summarize Written Text 10 min, Write Essay 20 min, '
    'Summarize Spoken Text 10 min.';
