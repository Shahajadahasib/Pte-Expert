import '../spec/task_specs.dart';
import '../spec/task_type.dart';

/// Phases of one speaking item in Examination Mode.
enum SpeakingPhase {
  /// Short look at the screen before the audio (e.g. Retell Lecture image).
  leadIn,

  /// Prompt audio playing (it plays once and can't be replayed).
  promptAudio,

  /// Preparation countdown before the microphone opens.
  preparing,

  /// Microphone open.
  recording,

  /// Recording finished. The item can be submitted.
  completed,
}

/// Why recording stopped.
enum StopReason { timeUp, noSpeechStarted, silenceAfterSpeech }

class SpeakingState {
  const SpeakingState(this.phase, this.remainingInPhase, {this.stopReason});
  final SpeakingPhase phase;

  /// Time left in the current phase (zero when completed).
  final Duration remainingInPhase;
  final StopReason? stopReason;
  @override
  String toString() => 'SpeakingState($phase, $remainingInPhase, $stopReason)';
}

/// A pure, clock-free timeline for one speaking item.
///
/// The UI gives it the elapsed time since the item was shown, plus
/// voice-activity timestamps from the recorder. Being pure makes it fully
/// unit-testable and safe to rebuild after an app restart.
class SpeakingTimeline {
  SpeakingTimeline({
    required this.prep,
    required this.recordWindow,
    this.leadIn = Duration.zero,
    this.promptAudio = Duration.zero,
    this.silenceStop = silenceAutoStop,
  });

  /// [silenceStop] is null when Pearson states no silence rule for the task.

  /// Builds a timeline from the task catalogue.
  ///
  /// [promptAudio] is the actual length of the item's audio asset.
  ///
  /// [prepOverride] / [recordWindowOverride] carry per-item values, e.g.
  /// Read Aloud, whose windows Pearson says vary by item.
  factory SpeakingTimeline.forTask(
    TaskType type, {
    Duration promptAudio = Duration.zero,
    Duration? prepOverride,
    Duration? recordWindowOverride,
  }) {
    final spec = taskSpecs[type]!;
    if (spec.prepTime == null || spec.responseTime == null) {
      throw ArgumentError.value(type, 'type', 'is not a speaking task');
    }
    return SpeakingTimeline(
      leadIn: type == TaskType.retellLecture
          ? const Duration(seconds: 3) // Pearson: 3 s to look at the image
          : Duration.zero,
      promptAudio: promptAudio,
      prep: prepOverride ?? spec.prepTime!.duration,
      recordWindow: recordWindowOverride ?? spec.responseTime!.duration,
      silenceStop: silenceRuleTasks.contains(type) ? silenceAutoStop : null,
    );
  }

  final Duration leadIn;
  final Duration promptAudio;
  final Duration prep;
  final Duration recordWindow;
  final Duration? silenceStop;

  Duration get recordingStartsAt => leadIn + promptAudio + prep;
  Duration get recordingEndsAt => recordingStartsAt + recordWindow;

  /// [firstVoiceAt] and [lastVoiceAt] are elapsed times (from item start)
  /// when the recorder last detected speech. Both are null until speech starts.
  SpeakingState stateAt(
    Duration elapsed, {
    Duration? firstVoiceAt,
    Duration? lastVoiceAt,
  }) {
    if (elapsed < leadIn) {
      return SpeakingState(SpeakingPhase.leadIn, leadIn - elapsed);
    }
    final audioEnd = leadIn + promptAudio;
    if (elapsed < audioEnd) {
      return SpeakingState(SpeakingPhase.promptAudio, audioEnd - elapsed);
    }
    if (elapsed < recordingStartsAt) {
      return SpeakingState(
          SpeakingPhase.preparing, recordingStartsAt - elapsed);
    }

    // Recording phase: apply the published 3-second silence rules, only for
    // the tasks where Pearson states them.
    final stop = silenceStop;
    if (stop != null) {
      final noStartDeadline = recordingStartsAt + stop;
      if (firstVoiceAt == null || firstVoiceAt < recordingStartsAt) {
        // Voice before the mic opens is not recorded, so treat it as no speech.
        if (elapsed >= noStartDeadline && noStartDeadline <= recordingEndsAt) {
          return const SpeakingState(
            SpeakingPhase.completed,
            Duration.zero,
            stopReason: StopReason.noSpeechStarted,
          );
        }
      } else {
        final last = lastVoiceAt ?? firstVoiceAt;
        final silenceDeadline = last + stop;
        if (elapsed >= silenceDeadline && silenceDeadline < recordingEndsAt) {
          return const SpeakingState(
            SpeakingPhase.completed,
            Duration.zero,
            stopReason: StopReason.silenceAfterSpeech,
          );
        }
      }
    }
    if (elapsed >= recordingEndsAt) {
      return const SpeakingState(SpeakingPhase.completed, Duration.zero,
          stopReason: StopReason.timeUp);
    }
    return SpeakingState(SpeakingPhase.recording, recordingEndsAt - elapsed);
  }
}
