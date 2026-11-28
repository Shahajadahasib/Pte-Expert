"""Task catalogue facts the server needs. Mirrors pte_core task_specs.dart."""

from __future__ import annotations

SPEAKING_WRITING, READING, LISTENING = "speakingWriting", "reading", "listening"

# Official order (Pearson format pages). Names match the Dart TaskType enum.
TASK_SECTION: dict[str, str] = {
    "personalIntroduction": SPEAKING_WRITING,
    "readAloud": SPEAKING_WRITING,
    "repeatSentence": SPEAKING_WRITING,
    "describeImage": SPEAKING_WRITING,
    "retellLecture": SPEAKING_WRITING,
    "answerShortQuestion": SPEAKING_WRITING,
    "summarizeGroupDiscussion": SPEAKING_WRITING,
    "respondToSituation": SPEAKING_WRITING,
    "summarizeWrittenText": SPEAKING_WRITING,
    "writeEssay": SPEAKING_WRITING,
    "readingWritingFillInBlanks": READING,
    "readingMultipleChoiceMultiple": READING,
    "reorderParagraphs": READING,
    "readingFillInBlanks": READING,
    "readingMultipleChoiceSingle": READING,
    "summarizeSpokenText": LISTENING,
    "listeningMultipleChoiceMultiple": LISTENING,
    "listeningFillInBlanks": LISTENING,
    "highlightCorrectSummary": LISTENING,
    "listeningMultipleChoiceSingle": LISTENING,
    "selectMissingWord": LISTENING,
    "highlightIncorrectWords": LISTENING,
    "writeFromDictation": LISTENING,
}
TASK_ORDER: dict[str, int] = {t: i for i, t in enumerate(TASK_SECTION)}
SECTION_ORDER = [SPEAKING_WRITING, READING, LISTENING]
SCORED_TASKS = [t for t in TASK_SECTION if t != "personalIntroduction"]
assert len(SCORED_TASKS) == 22
