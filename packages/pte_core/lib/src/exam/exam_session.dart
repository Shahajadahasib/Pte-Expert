import '../spec/task_type.dart';

/// One item slot in a test form.
class ExamSlot {
  const ExamSlot({
    required this.seq,
    required this.itemId,
    required this.type,
    required this.section,
  });
  final int seq;
  final String itemId;
  final TaskType type;
  final Section section;

  Map<String, Object?> toJson() => {
        'seq': seq,
        'itemId': itemId,
        'type': type.name,
        'section': section.name,
      };

  factory ExamSlot.fromJson(Map<String, Object?> j) => ExamSlot(
        seq: j['seq'] as int,
        itemId: j['itemId'] as String,
        type: TaskType.values.byName(j['type'] as String),
        section: Section.values.byName(j['section'] as String),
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
/// - When a section's deadline passes, its remaining items are recorded as
///   unanswered and the next section starts at that same moment (so time
///   spent offline still counts).
/// - When the final section ends, the attempt is submitted automatically.
///
/// The server is the authority for deadlines. The client keeps a copy so it
/// can count down offline and resume after a crash.
class ExamSession {
  ExamSession({
    required this.attemptId,
    required this.slots,
    required this.sectionDurations,
    Map<Section, DateTime>? sectionDeadlines,
    this.currentIndex = 0,
    Map<int, Map<String, Object?>>? responses,
    this.status = ExamStatus.notStarted,
  })  : sectionDeadlines = sectionDeadlines ?? {},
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
  int currentIndex;
  ExamStatus status;

  /// seq → response payload. A missing seq at submission means unanswered.
  final Map<int, Map<String, Object?>> responses;

  ExamSlot? get current =>
      status == ExamStatus.inProgress ? slots[currentIndex] : null;

  /// Starts the attempt and the first section's clock.
  void start(DateTime now) {
    if (status != ExamStatus.notStarted) return;
    status = ExamStatus.inProgress;
    _startSectionOf(currentIndex, now);
  }

  void _startSectionOf(int index, DateTime at) {
    final section = slots[index].section;
    sectionDeadlines.putIfAbsent(
        section, () => at.add(sectionDurations[section]!));
  }

  void _moveTo(int index, DateTime at) {
    if (index >= slots.length) {
      status = ExamStatus.submitted;
      return;
    }
    currentIndex = index;
    _startSectionOf(index, at);
  }

  Duration remainingInSection(DateTime now) {
    final c = current;
    if (c == null) return Duration.zero;
    final left = sectionDeadlines[c.section]!.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  /// Skips past every section whose deadline has passed. Returns true if
  /// anything changed. Call it on every tick and on resume.
  bool enforceDeadlines(DateTime now) {
    var changed = false;
    while (status == ExamStatus.inProgress) {
      final section = slots[currentIndex].section;
      final deadline = sectionDeadlines[section]!;
      if (now.isBefore(deadline)) break;
      var i = currentIndex;
      while (i < slots.length && slots[i].section == section) {
        i++;
      }
      changed = true;
      _moveTo(i, deadline);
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
    _moveTo(currentIndex + 1, now);
  }

  /// Ends the attempt now (candidate chose to finish). Unanswered items stay
  /// unanswered.
  void finish() {
    if (status == ExamStatus.inProgress) status = ExamStatus.submitted;
  }

  /// The seqs with no recorded response (shown in the final report).
  List<int> get unanswered => [
        for (final s in slots)
          if (!responses.containsKey(s.seq)) s.seq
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
        'currentIndex': currentIndex,
        'status': status.name,
        'responses': {
          for (final e in responses.entries) '${e.key}': e.value,
        },
      };

  factory ExamSession.fromJson(Map<String, Object?> j) => ExamSession(
        attemptId: j['attemptId'] as String,
        slots: [
          for (final s in j['slots'] as List)
            ExamSlot.fromJson((s as Map).cast<String, Object?>()),
        ],
        sectionDurations: {
          for (final e in (j['sectionDurations'] as Map).entries)
            Section.values.byName(e.key as String):
                Duration(milliseconds: e.value as int),
        },
        sectionDeadlines: {
          for (final e in (j['sectionDeadlines'] as Map).entries)
            Section.values.byName(e.key as String):
                DateTime.parse(e.value as String),
        },
        currentIndex: j['currentIndex'] as int,
        status: ExamStatus.values.byName(j['status'] as String),
        responses: {
          for (final e in (j['responses'] as Map).entries)
            int.parse(e.key as String):
                (e.value as Map).cast<String, Object?>(),
        },
      );
}
