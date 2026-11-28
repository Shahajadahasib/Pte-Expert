/// The test parts as Pearson names them.
enum Section { speakingWriting, reading, listening }

/// Communicative skills reported on the PTE Academic score report.
enum Skill { listening, reading, speaking, writing }

/// How Pearson awards points for an item type.
enum ScoringKind { correctIncorrect, partialCredit, unscored }

/// Traits named in the Score Guide glossary and scoring criteria.
enum Trait {
  content,
  form,
  pronunciation,
  oralFluency,
  grammar,
  vocabulary,
  vocabularyRange,
  spelling,
  developmentStructureCoherence,
  generalLinguisticRange,
}

/// All PTE Academic task types: 22 scored types plus the unscored
/// Personal Introduction.
///
/// Declaration order follows the official test order: Speaking & Writing,
/// then Reading, then Listening. This is the order on Pearson's format pages.
enum TaskType {
  personalIntroduction,
  readAloud,
  repeatSentence,
  describeImage,
  retellLecture,
  answerShortQuestion,
  summarizeGroupDiscussion,
  respondToSituation,
  summarizeWrittenText,
  writeEssay,
  readingWritingFillInBlanks,
  readingMultipleChoiceMultiple,
  reorderParagraphs,
  readingFillInBlanks,
  readingMultipleChoiceSingle,
  summarizeSpokenText,
  listeningMultipleChoiceMultiple,
  listeningFillInBlanks,
  highlightCorrectSummary,
  listeningMultipleChoiceSingle,
  selectMissingWord,
  highlightIncorrectWords,
  writeFromDictation,
}
