"""Scores a stored response for an item version (objective + Form rules only)."""

from __future__ import annotations

from dataclasses import asdict
from typing import Any

from . import form_rules as fr
from . import objective as ob

FORM_TASKS = {
    "summarizeWrittenText": fr.summarize_written_text_form,
    "writeEssay": fr.write_essay_form,
    "summarizeSpokenText": fr.summarize_spoken_text_form,
}
SINGLE = {
    "readingMultipleChoiceSingle",
    "listeningMultipleChoiceSingle",
    "highlightCorrectSummary",
    "selectMissingWord",
}
MULTI = {"readingMultipleChoiceMultiple", "listeningMultipleChoiceMultiple"}
CHOICE_BLANKS = {"readingFillInBlanks", "readingWritingFillInBlanks"}


class NotScorableHere(Exception):
    """Task needs the speech/writing AI pipeline (later phases)."""


def _blanks(resp: dict, n: int) -> list[str | None]:
    given = list(resp.get("blanks") or [])
    return [given[i] if i < len(given) else None for i in range(n)]


def score(task: str, key: dict, resp: dict) -> dict[str, Any]:
    """Returns {points, max_points, gated, details, rules_version}."""
    if task in FORM_TASKS:
        f = FORM_TASKS[task](str(resp.get("text") or ""))
        # Only Form is deterministic. Other traits need the writing pipeline,
        # so the item total is reported as Form-only and flagged incomplete.
        return {
            "points": f.band,
            "max_points": f.max_band,
            "gated": f.gates_item_to_zero,
            "details": {"form": asdict(f), "incomplete": True},
            "rules_version": fr.FORM_RULES_VERSION,
        }
    if task in SINGLE:
        r = ob.score_single_answer(resp.get("selected"), key["correct"])
    elif task in MULTI:
        r = ob.score_multiple_answers(resp.get("selected") or [], key["correct"])
    elif task == "reorderParagraphs":
        r = ob.score_reorder(list(resp.get("order") or []), key["order"])
    elif task in CHOICE_BLANKS:
        r = ob.score_choice_blanks(_blanks(resp, len(key["blanks"])), key["blanks"])
    elif task == "listeningFillInBlanks":
        r = ob.score_typed_blanks(_blanks(resp, len(key["blanks"])), key["blanks"])
    elif task == "highlightIncorrectWords":
        r = ob.score_highlight_incorrect_words(resp.get("highlighted") or [], key["errors"])
    elif task == "writeFromDictation":
        text = str(resp.get("text") or "")
        r = ob.score_write_from_dictation(text, key["reference"], key.get("variants"))
        ordered = ob.score_write_from_dictation_ordered(text, key["reference"], key.get("variants"))
        # D-08: both results are reported; `points` is the order-insensitive one.
        return {
            "points": r.points,
            "max_points": r.max_points,
            "gated": False,
            "details": {
                **asdict(r),
                "order_sensitive_points": ordered.points,
                "assumption": ob.WFD_ASSUMPTION_NOTE,
            },
            "rules_version": ob.OBJECTIVE_RULES_VERSION,
        }
    else:
        raise NotScorableHere(task)
    return {
        "points": r.points,
        "max_points": r.max_points,
        "gated": False,
        "details": asdict(r),
        "rules_version": ob.OBJECTIVE_RULES_VERSION,
    }
