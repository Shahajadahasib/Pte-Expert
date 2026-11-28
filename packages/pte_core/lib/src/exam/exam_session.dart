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

enum ExamStatus { inProgress, submitted }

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
/// - Each section has a hard deadline. When it passes, the remaining items in
///   that section are recorded as unanswered and the attempt moves on.
/// - When the final section ends, the attempt is submitted automatically.
///
/// The server is the authority for deadlines. The client keeps a copy so it
/// can count down offline and resume after a crash.
class ExamSession {
  ExamSession({
    required this.attemptId,
    required this.slots,
    required this.sectionDeadlines,
    this.currentIndex = 0,
    Map<int, Map<String, Object?>>? responses,
    this.status = ExamStatus.inProgress,
  }) : responses = responses ?? {} {
    if (slots.isEmpty) throw ArgumentError('slots must not be empty');
    for (final s in slots) {
      if (!sectionDeadlines.containsKey(s.section)) {
        throw ArgumentError('missing deadline for ${s.section}');
      }
    }
  }

  final String attemptId;
  final List<ExamSlot> slots;
  final Map<Section, DateTime> sectionDeadlines;
  int currentIndex;
  ExamStatus status;

  /// seq → response payload. A missing seq at submission means unanswered.
  final Map<int, Map<String, Object?>> responses;

  ExamSlot? get current =>
      status == ExamStatus.submitted ? null : slots[currentIndex];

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
    while (status == ExamStatus.inProgress &&
        !now.isBefore(sectionDeadlines[slots[currentIndex].section]!)) {
      final expired = slots[currentIndex].section;
      var i = currentIndex;
      while (i < slots.length && slots[i].section == expired) {
        i++;
      }
      changed = true;
      if (i >= slots.length) {
        status = ExamStatus.submitted;
      } else {
        currentIndex = i;
      }
    }
    return changed;
  }

  /// Records the response for the current item and advances.
  void submitCurrent(int seq, Map<String, Object?> response, DateTime now) {
    enforceDeadlines(now);
    final c = current;
    if (c == null) throw ExamRuleViolation('attempt already submitted');
    if (seq != c.seq) {
      throw ExamRuleViolation('expected seq ${c.seq}, got $seq');
    }
    responses[seq] = Map.unmodifiable(response);
    if (currentIndex + 1 >= slots.length) {
      status = ExamStatus.submitted;
    } else {
      currentIndex++;
    }
  }

  /// The seqs with no recorded response (shown in the final report).
  List<int> get unanswered =>
      [for (final s in slots) if (!responses.containsKey(s.seq)) s.seq];

  Map<String, Object?> toJson() => {
        'attemptId': attemptId,
        'slots': [for (final s in slots) s.toJson()],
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
