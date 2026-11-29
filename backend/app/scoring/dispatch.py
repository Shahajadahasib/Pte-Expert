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


# ---- Payload bounds (Review 1, R7). Generous for real answers, small enough
# that scoring (incl. O(n*m) ordered WFD) stays cheap.
MAX_TEXT_CHARS = {"writeFromDictation": 1_000, "writeEssay": 6_000}
DEFAULT_MAX_TEXT_CHARS = 2_000
MAX_LIST_LEN = 50
MAX_PAYLOAD_CHARS = 20_000


class InvalidResponse(ValueError):
    """The answer payload is malformed or too large to score."""


def validate_response(task: str, resp: dict) -> None:
    import json

    if not isinstance(resp, dict):
        raise InvalidResponse("response must be an object")
    if len(json.dumps(resp)) > MAX_PAYLOAD_CHARS:
        raise InvalidResponse("response too large")
    text = resp.get("text")
    if text is not None:
        if not isinstance(text, str):
            raise InvalidResponse("text must be a string")
        if len(text) > MAX_TEXT_CHARS.get(task, DEFAULT_MAX_TEXT_CHARS):
            raise InvalidResponse("text too long for this task")
    for k in ("selected", "order", "blanks", "highlighted"):
        v = resp.get(k)
        if isinstance(v, list) and len(v) > MAX_LIST_LEN:
            raise InvalidResponse(f"{k} has too many entries")


def max_points(task: str, key: dict) -> int | None:
    """Objective maximum for an item, derived from its answer key; None for
    tasks without a deterministic maximum (Form-only or AI-scored) (R5)."""
    if task in SINGLE or task == "answerShortQuestion":
        return 1
    if task in MULTI:
        return len(key.get("correct") or [])
    if task == "reorderParagraphs":
        return max(len(key.get("order") or []) - 1, 0)
    if task in CHOICE_BLANKS or task == "listeningFillInBlanks":
        return len(key.get("blanks") or [])
    if task == "highlightIncorrectWords":
        return len(key.get("errors") or [])
    if task == "writeFromDictation":
        from .text import normalised_words

        return len(normalised_words(key.get("reference") or ""))
    return None
