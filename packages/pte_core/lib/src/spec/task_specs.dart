import 'task_type.dart';

/// Where a fact came from, so every number can be traced.
enum Provenance {
  /// Read directly from an official Pearson source (see [TaskSpec.source]).
  verified,

  /// Pearson's source is ambiguous or conflicts with an earlier edition.
  uncertain,

  /// Our own product decision. Pearson does not publish the value.
  experimental,
}

/// An inclusive integer range, e.g. "6-7 items per test".
class IntRange {
  const IntRange(this.min, this.max) : assert(min <= max);
  final int min;
  final int max;
  bool contains(int v) => v >= min && v <= max;
  @override
  String toString() => min == max ? '$min' : '$min-$max';
}

/// A timing value plus how sure we are of it.
class Timing {
  const Timing(this.duration, this.provenance, {this.note});
  final Duration duration;
  final Provenance provenance;
  final String? note;
}

/// Per-item-type facts used by the exam engine and the scorers.
class TaskSpec {
  const TaskSpec({
    required this.type,
    required this.displayName,
    required this.section,
    required this.itemsPerTest,
    required this.scoring,
    required this.skills,
    this.skillsProvenance = Provenance.verified,
    this.traitMax = const {},
    this.prepTime,
    this.responseTime,
    this.promptLimit,
    this.humanContentReview = false,
    this.source = _guide,
  });

  final TaskType type;
  final String displayName;
  final Section section;
  final IntRange itemsPerTest;
  final ScoringKind scoring;

  /// Skills exactly as printed in the July 2025 Score Guide.
  final Set<Skill> skills;
  final Provenance skillsProvenance;

  /// Maximum band per trait. An empty map means the item is scored per
  /// response unit: per blank, option, pair or word.
  final Map<Trait, int> traitMax;

  /// Preparation time before the microphone opens (speaking), or null.
  final Timing? prepTime;

  /// Recording time (speaking) or writing time (SWT / WE / SST), or null when
  /// the item is only section-timed.
  final Timing? responseTime;

  /// Human-readable prompt limit, e.g. "text up to 60 words".
  final String? promptLimit;

  /// True when Pearson says the Content trait gets a human expert review.
  final bool humanContentReview;

  final String source;

  bool get isSpeaking =>
      section == Section.speakingWriting &&
      prepTime != null &&
      type != TaskType.summarizeWrittenText &&
      type != TaskType.writeEssay;
}

const _guide = 'Pearson PTE Academic Score Guide (Test Taker), July 2025 web '
    'edition; Pearson test format pages; retrieved 2026-11-28';

const _v = Provenance.verified;
const _u = Provenance.uncertain;
const _x = Provenance.experimental;

Duration _s(int s) => Duration(seconds: s);

/// The catalogue. See docs/01-product-and-pte-requirements.md for context.
final Map<TaskType, TaskSpec> taskSpecs = {
  for (final s in <TaskSpec>[
    TaskSpec(
      type: TaskType.personalIntroduction,
      displayName: 'Personal Introduction',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(1, 1),
      scoring: ScoringKind.unscored,
      skills: const {},
      prepTime: Timing(_s(25), _v),
      responseTime: Timing(_s(30), _v),
    ),
    TaskSpec(
      type: TaskType.readAloud,
      displayName: 'Read Aloud',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(6, 7),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.speaking},
      traitMax: const {Trait.pronunciation: 5, Trait.oralFluency: 5},
      prepTime: Timing(_s(35), _u,
          note: 'Pearson: 30-40 s depending on item; we use 35 s by default'),
      responseTime: Timing(_s(40), _x,
          note: 'Pearson: "varies by item, depending on the length of text"'),
      promptLimit: 'text up to 60 words',
    ),
    TaskSpec(
      type: TaskType.repeatSentence,
      displayName: 'Repeat Sentence',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(10, 12),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening, Skill.speaking},
      traitMax: const {
        Trait.content: 3,
        Trait.pronunciation: 5,
        Trait.oralFluency: 5,
      },
      prepTime: Timing(Duration.zero, _v, note: 'Mic opens after the audio'),
      responseTime: Timing(_s(15), _v),
      promptLimit: 'audio 3-9 s',
    ),
    TaskSpec(
      type: TaskType.describeImage,
      displayName: 'Describe Image',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(5, 6),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.speaking},
      traitMax: const {
        Trait.content: 6,
        Trait.pronunciation: 5,
        Trait.oralFluency: 5,
      },
      prepTime: Timing(_s(25), _v),
      responseTime: Timing(_s(40), _v),
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.retellLecture,
      displayName: 'Retell Lecture',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening, Skill.speaking},
      traitMax: const {
        Trait.content: 6,
        Trait.pronunciation: 5,
        Trait.oralFluency: 5,
      },
      prepTime: Timing(_s(10), _v),
      responseTime: Timing(_s(40), _v),
      promptLimit: 'audio up to 90 s',
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.answerShortQuestion,
      displayName: 'Answer Short Question',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(5, 6),
      scoring: ScoringKind.correctIncorrect,
      skills: const {Skill.listening},
      skillsProvenance: _u,
      traitMax: const {Trait.vocabulary: 1},
      prepTime: Timing(Duration.zero, _v, note: 'Mic opens after the audio'),
      responseTime: Timing(_s(10), _v),
      promptLimit: 'audio 3-9 s',
    ),
    TaskSpec(
      type: TaskType.summarizeGroupDiscussion,
      displayName: 'Summarize Group Discussion',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening, Skill.speaking},
      traitMax: const {
        Trait.content: 6,
        Trait.pronunciation: 5,
        Trait.oralFluency: 5,
      },
      prepTime: Timing(_s(10), _v),
      responseTime: Timing(_s(120), _v),
      promptLimit: 'audio up to 3 min, three speakers',
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.respondToSituation,
      displayName: 'Respond to a Situation',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.speaking},
      traitMax: const {
        Trait.content: 6,
        Trait.pronunciation: 5,
        Trait.oralFluency: 5,
      },
      prepTime: Timing(_s(10), _v),
      responseTime: Timing(_s(40), _v),
      promptLimit: 'text up to 60 words (also played as audio)',
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.summarizeWrittenText,
      displayName: 'Summarize Written Text',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(2, 2),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.reading, Skill.writing},
      traitMax: const {
        Trait.content: 4,
        Trait.form: 1,
        Trait.grammar: 2,
        Trait.vocabulary: 2,
      },
      responseTime: Timing(_s(600), _v),
      promptLimit: 'text up to 300 words',
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.writeEssay,
      displayName: 'Write Essay',
      section: Section.speakingWriting,
      itemsPerTest: const IntRange(1, 1),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.writing},
      traitMax: const {
        Trait.content: 6,
        Trait.form: 2,
        Trait.developmentStructureCoherence: 6,
        Trait.grammar: 2,
        Trait.generalLinguisticRange: 6,
        Trait.vocabularyRange: 2,
        Trait.spelling: 2,
      },
      responseTime: Timing(_s(1200), _v),
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.readingWritingFillInBlanks,
      displayName: 'Reading & Writing: Fill in the Blanks',
      section: Section.reading,
      itemsPerTest: const IntRange(5, 6),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.reading},
      skillsProvenance: _u,
      promptLimit: 'text up to 200 words',
    ),
    TaskSpec(
      type: TaskType.readingMultipleChoiceMultiple,
      displayName: 'Multiple Choice, Multiple Answers (Reading)',
      section: Section.reading,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.reading},
    ),
    TaskSpec(
      type: TaskType.reorderParagraphs,
      displayName: 'Re-order Paragraphs',
      section: Section.reading,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.reading},
    ),
    TaskSpec(
      type: TaskType.readingFillInBlanks,
      displayName: 'Reading: Fill in the Blanks',
      section: Section.reading,
      itemsPerTest: const IntRange(4, 5),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.reading},
    ),
    TaskSpec(
      type: TaskType.readingMultipleChoiceSingle,
      displayName: 'Multiple Choice, Single Answer (Reading)',
      section: Section.reading,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.correctIncorrect,
      skills: const {Skill.reading},
    ),
    TaskSpec(
      type: TaskType.summarizeSpokenText,
      displayName: 'Summarize Spoken Text',
      section: Section.listening,
      itemsPerTest: const IntRange(1, 1),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening, Skill.writing},
      traitMax: const {
        Trait.content: 4,
        Trait.form: 2,
        Trait.grammar: 2,
        Trait.vocabulary: 2,
        Trait.spelling: 2,
      },
      responseTime: Timing(_s(600), _v),
      promptLimit: 'audio 60-90 s',
      humanContentReview: true,
    ),
    TaskSpec(
      type: TaskType.listeningMultipleChoiceMultiple,
      displayName: 'Multiple Choice, Multiple Answers (Listening)',
      section: Section.listening,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening},
    ),
    TaskSpec(
      type: TaskType.listeningFillInBlanks,
      displayName: 'Fill in the Blanks (Listening)',
      section: Section.listening,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening},
      skillsProvenance: _u,
    ),
    TaskSpec(
      type: TaskType.highlightCorrectSummary,
      displayName: 'Highlight Correct Summary',
      section: Section.listening,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.correctIncorrect,
      skills: const {Skill.listening, Skill.reading},
    ),
    TaskSpec(
      type: TaskType.listeningMultipleChoiceSingle,
      displayName: 'Multiple Choice, Single Answer (Listening)',
      section: Section.listening,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.correctIncorrect,
      skills: const {Skill.listening},
    ),
    TaskSpec(
      type: TaskType.selectMissingWord,
      displayName: 'Select Missing Word',
      section: Section.listening,
      itemsPerTest: const IntRange(1, 2),
      scoring: ScoringKind.correctIncorrect,
      skills: const {Skill.listening},
    ),
    TaskSpec(
      type: TaskType.highlightIncorrectWords,
      displayName: 'Highlight Incorrect Words',
      section: Section.listening,
      itemsPerTest: const IntRange(2, 3),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening, Skill.reading},
    ),
    TaskSpec(
      type: TaskType.writeFromDictation,
      displayName: 'Write from Dictation',
      section: Section.listening,
      itemsPerTest: const IntRange(3, 4),
      scoring: ScoringKind.partialCredit,
      skills: const {Skill.listening, Skill.writing},
    ),
  ])
    s.type: s,
};

/// Pause before listening audio starts, where Pearson states one (Listening
/// format page, retrieved 2026-11-29; docs/16). Types not listed have no
/// stated pause: their audio starts when the item is ready. Not invented.
const Map<TaskType, Duration> preAudioPause = {
  TaskType.listeningMultipleChoiceMultiple: Duration(seconds: 7),
  TaskType.listeningFillInBlanks: Duration(seconds: 7),
  TaskType.listeningMultipleChoiceSingle: Duration(seconds: 5),
  TaskType.highlightIncorrectWords: Duration(seconds: 10),
};

/// Prompt (audio) lengths Pearson states for listening tasks, in seconds
/// (same source). Used to validate generated or recorded audio.
const Map<TaskType, ({int min, int max})> listeningPromptSeconds = {
  TaskType.summarizeSpokenText: (min: 60, max: 90),
  TaskType.listeningMultipleChoiceMultiple: (min: 80, max: 120),
  TaskType.listeningFillInBlanks: (min: 30, max: 60),
  TaskType.highlightCorrectSummary: (min: 30, max: 90),
  TaskType.listeningMultipleChoiceSingle: (min: 30, max: 60),
  TaskType.selectMissingWord: (min: 20, max: 70),
  TaskType.highlightIncorrectWords: (min: 15, max: 50),
  TaskType.writeFromDictation: (min: 3, max: 5),
};

/// Section time ranges ("approx.") from the Score Guide.
const Map<Section, ({int minMinutes, int maxMinutes})> sectionMinutes = {
  Section.speakingWriting: (minMinutes: 76, maxMinutes: 84),
  Section.reading: (minMinutes: 23, maxMinutes: 30),
  Section.listening: (minMinutes: 31, maxMinutes: 39),
};

/// Questions per test, per the Score Guide.
const IntRange questionsPerTest = IntRange(65, 75);

/// Pearson's documented silence rule: the recording stops if the candidate
/// doesn't start speaking within 3 s, or pauses for 3 s.
const Duration silenceAutoStop = Duration(seconds: 3);

/// Tasks whose answer window is a per-question timer in the real test
/// (Pearson format pages, verified 2026-11-29):
/// - Summarize Written Text: "10 minutes to write your summary"
/// - Write Essay: "20 minutes to write your essay"
/// - Summarize Spoken Text: "10 minutes to listen and write your summary"
///   (the timer includes the audio).
/// Speaking tasks are also per-item timed, but by [SpeakingTimeline], which
/// models preparation and recording phases instead of one deadline.
const Map<TaskType, Duration> writtenItemTimeLimits = {
  TaskType.summarizeWrittenText: Duration(minutes: 10),
  TaskType.writeEssay: Duration(minutes: 20),
  TaskType.summarizeSpokenText: Duration(minutes: 10),
};

/// Item time limit for exam slots, or null when the item is only
/// section-timed (Reading; Listening except SST).
Duration? itemTimeLimit(TaskType type) => writtenItemTimeLimits[type];

/// Speaking tasks for which Pearson states the 3-second silence rule
/// (recording stops if speech does not start within 3 s, or pauses for 3 s).
/// Stated for Answer Short Question, "This also applies to … Read aloud,
/// Repeat Sentence, Describe Image and Re-tell Lecture". It is NOT stated for
/// Summarize Group Discussion, Respond to a Situation or Personal
/// Introduction, so it is not applied to them (decision D-09).
const Set<TaskType> silenceRuleTasks = {
  TaskType.answerShortQuestion,
  TaskType.readAloud,
  TaskType.repeatSentence,
  TaskType.describeImage,
  TaskType.retellLecture,
};

/// Our implementation tolerance (not a Pearson rule): an answer that reaches
/// the authority within this time after a deadline is still accepted. This
/// lets the client auto-submit the draft at expiry despite network latency.
const Duration submitGrace = Duration(seconds: 5);
