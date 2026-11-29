import 'dart:convert';

import 'package:pte_core/pte_core.dart';
import 'package:test/test.dart';

Duration s(num v) => Duration(milliseconds: (v * 1000).round());

void main() {
  group('SpeakingTimeline', () {
    test('Describe Image: 25 s prep then 40 s recording', () {
      final t = SpeakingTimeline.forTask(TaskType.describeImage);
      expect(t.stateAt(s(0)).phase, SpeakingPhase.preparing);
      expect(t.stateAt(s(24.9)).phase, SpeakingPhase.preparing);
      final rec = t.stateAt(s(26), firstVoiceAt: s(25.5), lastVoiceAt: s(26));
      expect(rec.phase, SpeakingPhase.recording);
      expect(rec.remainingInPhase, s(39));
      final done =
          t.stateAt(s(65), firstVoiceAt: s(25.5), lastVoiceAt: s(64.9));
      expect(done.phase, SpeakingPhase.completed);
      expect(done.stopReason, StopReason.timeUp);
    });

    test('Retell Lecture: 3 s look, audio, 10 s prep, 40 s record', () {
      final t =
          SpeakingTimeline.forTask(TaskType.retellLecture, promptAudio: s(80));
      expect(t.stateAt(s(1)).phase, SpeakingPhase.leadIn);
      expect(t.stateAt(s(50)).phase, SpeakingPhase.promptAudio);
      expect(t.stateAt(s(85)).phase, SpeakingPhase.preparing);
      expect(t.recordingStartsAt, s(93));
      expect(t.recordingEndsAt, s(133));
    });

    test('stops when no speech within 3 s of mic opening', () {
      final t =
          SpeakingTimeline.forTask(TaskType.repeatSentence, promptAudio: s(5));
      expect(t.stateAt(s(7.9)).phase, SpeakingPhase.recording);
      final st = t.stateAt(s(8));
      expect(st.phase, SpeakingPhase.completed);
      expect(st.stopReason, StopReason.noSpeechStarted);
    });

    test('speech before the mic opens does not count', () {
      final t = SpeakingTimeline.forTask(TaskType.describeImage);
      final st = t.stateAt(s(28.5), firstVoiceAt: s(20), lastVoiceAt: s(24));
      expect(st.stopReason, StopReason.noSpeechStarted);
    });

    test('stops after 3 s of silence once speaking', () {
      final t = SpeakingTimeline.forTask(TaskType.describeImage);
      expect(t.stateAt(s(32.9), firstVoiceAt: s(26), lastVoiceAt: s(30)).phase,
          SpeakingPhase.recording);
      final st = t.stateAt(s(33), firstVoiceAt: s(26), lastVoiceAt: s(30));
      expect(st.stopReason, StopReason.silenceAfterSpeech);
    });

    test('silence rule is not applied where Pearson does not state it', () {
      for (final t in [
        TaskType.summarizeGroupDiscussion,
        TaskType.respondToSituation,
        TaskType.personalIntroduction,
      ]) {
        final tl = SpeakingTimeline.forTask(t, promptAudio: s(5));
        final start = tl.recordingStartsAt;
        // No speech for 10 s after the mic opens: still recording.
        expect(tl.stateAt(start + s(10)).phase, SpeakingPhase.recording,
            reason: '$t');
      }
    });

    test('silence rule applies to the five tasks Pearson names', () {
      expect(silenceRuleTasks, {
        TaskType.answerShortQuestion,
        TaskType.readAloud,
        TaskType.repeatSentence,
        TaskType.describeImage,
        TaskType.retellLecture,
      });
    });

    test('Read Aloud windows can be set per item', () {
      final tl = SpeakingTimeline.forTask(TaskType.readAloud,
          prepOverride: s(30), recordWindowOverride: s(35));
      expect(tl.recordingStartsAt, s(30));
      expect(tl.recordingEndsAt, s(65));
    });

    test('writing tasks are rejected', () {
      expect(() => SpeakingTimeline.forTask(TaskType.writeEssay),
          throwsArgumentError);
    });
  });

  group('ExamSession', () {
    final t0 = DateTime.utc(2026, 1, 1, 9);
    Duration m(int v) => Duration(minutes: v);
    ExamSession make() => ExamSession(
          attemptId: 'a1',
          slots: const [
            ExamSlot(
                seq: 0,
                itemId: 'swt-1',
                type: TaskType.summarizeWrittenText,
                section: Section.speakingWriting),
            ExamSlot(
                seq: 1,
                itemId: 'ro-1',
                type: TaskType.reorderParagraphs,
                section: Section.reading),
            ExamSlot(
                seq: 2,
                itemId: 'mcs-1',
                type: TaskType.readingMultipleChoiceSingle,
                section: Section.reading),
            ExamSlot(
                seq: 3,
                itemId: 'wfd-1',
                type: TaskType.writeFromDictation,
                section: Section.listening),
          ],
          sectionDurations: {
            Section.speakingWriting: m(10),
            Section.reading: m(30),
            Section.listening: m(30),
          },
        )..start(t0);

    test('cannot answer before start', () {
      final e = ExamSession(attemptId: 'x', slots: const [
        ExamSlot(
            seq: 0,
            itemId: 'i',
            type: TaskType.writeEssay,
            section: Section.speakingWriting),
      ], sectionDurations: {
        Section.speakingWriting: m(20)
      });
      expect(e.current, isNull);
      expect(
          () => e.submitCurrent(0, {}, t0), throwsA(isA<ExamRuleViolation>()));
    });

    test('answers strictly in order; no going back', () {
      final e = make();
      e.submitCurrent(0, {'text': 'x'}, t0);
      expect(() => e.submitCurrent(0, {'text': 'again'}, t0),
          throwsA(isA<ExamRuleViolation>()));
      expect(
          () => e.submitCurrent(2, {}, t0), throwsA(isA<ExamRuleViolation>()));
      expect(e.current!.seq, 1);
    });

    test('section clock starts when the section is reached', () {
      final e = make();
      e.submitCurrent(0, {}, t0.add(m(4)));
      expect(e.sectionDeadlines[Section.reading], t0.add(m(34)));
      expect(e.remainingInSection(t0.add(m(4))), m(30));
      expect(e.sectionDeadlines.containsKey(Section.listening), isFalse);
    });

    test('expired section skips its remaining items; next starts at deadline',
        () {
      final e = make();
      e.submitCurrent(0, {}, t0);
      e.submitCurrent(1, {}, t0.add(m(5)));
      e.enforceDeadlines(t0.add(m(45)));
      expect(e.current!.seq, 3);
      expect(e.unanswered, [2, 3]);
      expect(e.sectionDeadlines[Section.listening], t0.add(m(60)));
    });

    test('long offline gap auto-submits through every section', () {
      final e = make();
      e.enforceDeadlines(t0.add(const Duration(hours: 2)));
      expect(e.status, ExamStatus.submitted);
      expect(e.current, isNull);
      expect(e.unanswered, [0, 1, 2, 3]);
      expect(
          () => e.submitCurrent(0, {}, t0), throwsA(isA<ExamRuleViolation>()));
    });

    test('late submission after deadline + grace is rejected', () {
      final e = make();
      expect(
        () => e.submitCurrent(0, {}, t0.add(m(10)).add(submitGrace).add(s(1))),
        throwsA(isA<ExamRuleViolation>()),
      );
    });

    test('auto-submission within the grace period is accepted', () {
      final e = make();
      e.submitCurrent(0, {'text': 'draft'}, t0.add(m(10)).add(s(3)));
      expect(e.responses[0], {'text': 'draft'});
    });

    test('pre-1.5 saved sessions (no item timers) still load', () {
      final legacy = make().toJson()..remove('itemDeadlines');
      final restored = ExamSession.fromJson(
        (jsonDecode(jsonEncode(legacy)) as Map).cast<String, Object?>(),
      );
      expect(restored.itemDeadlines, isEmpty);
      expect(restored.current!.seq, 0);
    });

    test('finish ends the attempt early', () {
      final e = make()..submitCurrent(0, {}, t0);
      e.finish();
      expect(e.status, ExamStatus.submitted);
      expect(e.unanswered, [1, 2, 3]);
    });

    test('survives JSON round trip (crash recovery)', () {
      final e = make()..submitCurrent(0, {'text': 'summary'}, t0);
      final restored = ExamSession.fromJson(
          (jsonDecode(jsonEncode(e.toJson())) as Map).cast<String, Object?>());
      expect(restored.current!.seq, 1);
      expect(restored.responses[0], {'text': 'summary'});
      expect(restored.sectionDeadlines[Section.reading],
          e.sectionDeadlines[Section.reading]);
      expect(restored.sectionDurations, e.sectionDurations);
    });
  });
}
