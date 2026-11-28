"""Structural checks on item content and answer keys before they are stored.

These catch broken items (e.g. an answer key that is not among the options)
before a student ever sees them. Quality and difficulty review stays human.
"""

from __future__ import annotations

from ..scoring.dispatch import CHOICE_BLANKS, FORM_TASKS, MULTI, SINGLE
from ..spec import TASK_SECTION


def validate_item(task: str, content: dict, key: dict) -> list[str]:
    errs: list[str] = []
    if task not in TASK_SECTION:
        return [f"unknown task_type {task!r}"]
    opts = content.get("options")
    if task in SINGLE:
        if not isinstance(opts, dict) or len(opts) < 2:
            errs.append("content.options must map at least 2 option ids to text")
        elif key.get("correct") not in opts:
            errs.append("answer_key.correct must be one of the options")
    elif task in MULTI:
        correct = key.get("correct")
        if not isinstance(opts, dict) or len(opts) < 3:
            errs.append("content.options must have at least 3 options")
        elif not isinstance(correct, list) or not correct:
            errs.append("answer_key.correct must be a non-empty list")
        elif not set(correct) <= set(opts):
            errs.append("answer_key.correct contains ids that are not options")
        elif len(set(correct)) == len(opts):
            errs.append("not every option may be correct")
    elif task == "reorderParagraphs":
        paras = content.get("paragraphs") or {}
        order = key.get("order") or []
        if len(paras) < 2:
            errs.append("content.paragraphs needs at least 2 entries")
        if sorted(order) != sorted(paras):
            errs.append("answer_key.order must be a permutation of paragraph ids")
        if content.get("shuffled") == order:
            errs.append("content.shuffled must differ from the correct order")
    elif task in CHOICE_BLANKS or task == "listeningFillInBlanks":
        n = len(content.get("segments") or []) - 1
        blanks = key.get("blanks") or []
        if n < 1 or len(blanks) != n:
            errs.append(f"answer_key.blanks must have one entry per gap ({n})")
        if task == "readingFillInBlanks":
            bank = set(content.get("word_bank") or [])
            if any(not set(b) <= bank for b in blanks):
                errs.append("every blank answer must be in content.word_bank")
        if task == "readingWritingFillInBlanks":
            options = content.get("options") or []
            if len(options) != n or any(
                not set(b) <= set(o) for b, o in zip(blanks, options, strict=False)
            ):
                errs.append("every blank answer must be in that blank's options")
    elif task == "highlightIncorrectWords":
        if not key.get("errors"):
            errs.append("answer_key.errors must list at least one word index")
    elif task == "writeFromDictation":
        if not key.get("reference"):
            errs.append("answer_key.reference is required")
    elif task in FORM_TASKS:
        if not (content.get("passage") or content.get("prompt")):
            errs.append("content.passage or content.prompt is required")
    return errs
