import '../spec/task_specs.dart';
import '../spec/task_type.dart';

/// One item slot in a test form.
class ExamSlot {
  const ExamSlot({
    required this.seq,
    required this.itemId,
    required this.type,
    required this.section,
    this.itemLimit,
  });

  /// Builds a slot whose item timer follows the verified task catalogue
  /// ([itemTimeLimit]): SWT 10 min, WE 20 min, SST 10 min, otherwise none.
  factory ExamSlot.forTask({
    required int seq,
    required String itemId,
    required TaskType type,
  }) =>
      ExamSlot(
        seq: seq,
        itemId: itemId,
        type: type,
        section: taskSpecs[type]!.section,
        itemLimit: itemTimeLimit(type),
      );

  final int seq;
  final String itemId;
  final TaskType type;
  final Section section;

  /// Per-question time limit, or null when the item is only section-timed.
  final Duration? itemLimit;

  Map<String, Object?> toJson() => {
        'seq': seq,
        'itemId': itemId,
        'type': type.name,
        'section': section.name,
        if (itemLimit != null) 'itemLimitMs': itemLimit!.inMilliseconds,
      };

  factory ExamSlot.fromJson(Map<String, Object?> j) => ExamSlot(
        seq: j['seq'] as int,
        itemId: j['itemId'] as String,
        type: TaskType.values.byName(j['type'] as String),
        section: Section.values.byName(j['section'] as String),
        itemLimit: j['itemLimitMs'] == null
            ? null
            : Duration(milliseconds: j['itemLimitMs'] as int),
      );
}

enum ExamStatus { notStarted, inProgress, submitted }

/// Thrown when a response breaks exam rules (out of order, after submission).
class ExamRuleViolation implements Exception {
  ExamRuleViolation(this.message);
  final String message;
  @override
  String toString() => 'ExamRuleViolation: $message';
}

/// Persistent, serialisable exam attempt state.
///
/// Rules modelled on the real test:
/// - Items are answered strictly in order. There is no going back.
/// - Each section has a time allowance. Its clock starts when the candidate
///   reaches the section's first item. Unused time is not carried over.
/// - Items with a per-question timer (SWT, WE, SST) also close at their own
///   deadline. An item closes at whichever deadline (item or section) comes
///   first.
/// - When a deadline passes, the item (or the rest of the section) is
///   recorded as unanswered and the next item or section starts at that same
///   moment, so time spent offline still counts.
/// - When the final section ends, the attempt is submitted automatically.
/// - An answer arriving within [grace] after its deadline is still accepted.
///   This is our network-latency tolerance for client auto-submission, not a
///   Pearson rule.
///
/// The server is the authority for deadlines. The client keeps a copy so it
/// can count down offline and resume after a crash.
class ExamSession {
  ExamSession({
    required this.attemptId,
    required this.slots,
    required this.sectionDurations,
    Map<Section, DateTime>? sectionDeadlines,
    Map<int, DateTime>? itemDeadlines,
    this.currentIndex = 0,
    Map<int, Map<String, Object?>>? responses,
    this.status = ExamStatus.notStarted,
    this.grace = submitGrace,
  })  : sectionDeadlines = sectionDeadlines ?? {},
        itemDeadlines = itemDeadlines ?? {},
        responses = responses ?? {} {
    if (slots.isEmpty) throw ArgumentError('slots must not be empty');
    for (final s in slots) {
      if (!sectionDurations.containsKey(s.section)) {
        throw ArgumentError('missing duration for ${s.section}');
      }
    }
  }

  final String attemptId;
  final List<ExamSlot> slots;
  final Map<Section, Duration> sectionDurations;

  /// Deadlines of sections that have started.
  final Map<Section, DateTime> sectionDeadlines;

  /// Deadlines of timed items that have started (seq → deadline).
  final Map<int, DateTime> itemDeadlines;
  int currentIndex;
  ExamStatus status;
  final Duration grace;

  /// seq → response payload. A missing seq at submission means unanswered.
  final Map<int, Map<String, Object?>> responses;

  ExamSlot? get current =>
      status == ExamStatus.inProgress ? slots[currentIndex] : null;

  /// Starts the attempt and the first section's clock.
  void start(DateTime now) {
    if (status != ExamStatus.notStarted) return;
    status = ExamStatus.inProgress;
    _enter(currentIndex, now);
  }

  void _enter(int index, DateTime at) {
    final slot = slots[index];
    sectionDeadlines.putIfAbsent(
      slot.section,
      () => at.add(sectionDurations[slot.section]!),
    );
    final limit = slot.itemLimit;
    if (limit != null) {
      itemDeadlines.putIfAbsent(slot.seq, () => at.add(limit));
    }
  }

  void _moveTo(int index, DateTime at) {
    if (index >= slots.length) {
      status = ExamStatus.submitted;
      return;
    }
    currentIndex = index;
    _enter(index, at);
  }

  /// The moment the current item closes (earlier of item and section deadline).
  DateTime? currentClosesAt() {
    final c = current;
    if (c == null) return null;
    final sec = sectionDeadlines[c.section]!;
    final item = itemDeadlines[c.seq];
    return item != null && item.isBefore(sec) ? item : sec;
  }

  Duration remainingInSection(DateTime now) {
    final c = current;
    if (c == null) return Duration.zero;
    return _nonNegative(sectionDeadlines[c.section]!.difference(now));
  }

  /// Time left on the current question's own timer, or null if it has none.
  Duration? remainingInItem(DateTime now) {
    final c = current;
    final d = c == null ? null : itemDeadlines[c.seq];
    return d == null ? null : _nonNegative(d.difference(now));
  }

  /// Time until the current item closes for any reason.
  Duration remaining(DateTime now) {
    final closes = currentClosesAt();
    return closes == null
        ? Duration.zero
        : _nonNegative(closes.difference(now));
  }

  static Duration _nonNegative(Duration d) => d.isNegative ? Duration.zero : d;

  /// Advances past every item or section whose deadline (plus [grace]) has
  /// passed. Returns true if anything changed. Call it on every tick and on
  /// resume.
  bool enforceDeadlines(DateTime now) {
    var changed = false;
    while (status == ExamStatus.inProgress) {
      final slot = slots[currentIndex];
      final secDeadline = sectionDeadlines[slot.section]!;
      final itemDeadline = itemDeadlines[slot.seq];
      if (!now.isBefore(secDeadline.add(grace)) &&
          (itemDeadline == null || !secDeadline.isAfter(itemDeadline))) {
        // Section over: skip the rest of the section.
        var i = currentIndex;
        while (i < slots.length && slots[i].section == slot.section) {
          i++;
        }
        changed = true;
        _moveTo(i, secDeadline);
      } else if (itemDeadline != null &&
          !now.isBefore(itemDeadline.add(grace))) {
        // Question timer over: move to the next question.
        changed = true;
        _moveTo(currentIndex + 1, itemDeadline);
      } else {
        break;
      }
    }
    return changed;
  }

  /// Records the response for the current item and advances.
  void submitCurrent(int seq, Map<String, Object?> response, DateTime now) {
    if (status == ExamStatus.notStarted) {
      throw ExamRuleViolation('attempt not started');
    }
    enforceDeadlines(now);
    final c = current;
    if (c == null) throw ExamRuleViolation('attempt already submitted');
    if (seq != c.seq) {
      throw ExamRuleViolation('expected seq ${c.seq}, got $seq');
    }
    responses[seq] = Map.unmodifiable(response);
    // An answer accepted inside the grace window must not give the next item
    // extra time: it starts at the earlier of now and the passed deadline
    // (Review 2, D-18).
    final closes = currentClosesAt()!;
    _moveTo(currentIndex + 1, closes.isBefore(now) ? closes : now);
  }

  /// Ends the attempt now (candidate chose to finish). Unanswered items stay
  /// unanswered.
  void finish() {
    if (status == ExamStatus.inProgress) status = ExamStatus.submitted;
  }

  /// The seqs with no recorded response (shown in the final report).
  List<int> get unanswered => [
        for (final s in slots)
          if (!responses.containsKey(s.seq)) s.seq,
      ];

  Map<String, Object?> toJson() => {
        'attemptId': attemptId,
        'slots': [for (final s in slots) s.toJson()],
        'sectionDurations': {
          for (final e in sectionDurations.entries)
            e.key.name: e.value.inMilliseconds,
        },
        'sectionDeadlines': {
          for (final e in sectionDeadlines.entries)
            e.key.name: e.value.toUtc().toIso8601String(),
        },
        'itemDeadlines': {
          for (final e in itemDeadlines.entries)
            '${e.key}': e.value.toUtc().toIso8601String(),
        },
        'currentIndex': currentIndex,
        'status': status.name,
        'graceMs': grace.inMilliseconds,
        'responses': {for (final e in responses.entries) '${e.key}': e.value},
      };

  /// Reads both the current format and the pre-1.5 format (no item timers).
  factory ExamSession.fromJson(Map<String, Object?> j) => ExamSession(
        attemptId: j['attemptId'] as String,
        slots: [
          for (final s in j['slots'] as List)
            ExamSlot.fromJson((s as Map).cast<String, Object?>()),
        ],
        sectionDurations: {
          for (final e in (j['sectionDurations'] as Map).entries)
            Section.values.byName(e.key as String): Duration(
              milliseconds: e.value as int,
            ),
        },
        sectionDeadlines: {
          for (final e in (j['sectionDeadlines'] as Map).entries)
            Section.values.byName(e.key as String): DateTime.parse(
              e.value as String,
            ),
        },
        itemDeadlines: {
          for (final e in ((j['itemDeadlines'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): DateTime.parse(e.value as String),
        },
        currentIndex: j['currentIndex'] as int,
        status: ExamStatus.values.byName(j['status'] as String),
        // Older saves have no grace: they used the default.
        grace: j['graceMs'] == null
            ? submitGrace
            : Duration(milliseconds: j['graceMs'] as int),
        responses: {
          for (final e in (j['responses'] as Map).entries)
            int.parse(e.key as String):
                (e.value as Map).cast<String, Object?>(),
        },
      );
}
