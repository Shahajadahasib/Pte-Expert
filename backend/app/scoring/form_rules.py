"""Published Form rules for SWT / WE / SST. Mirrors pte_core form_rules.dart."""

from __future__ import annotations

import re
from dataclasses import dataclass, field

from .text import has_punctuation, is_all_caps, is_bullets_only, sentences, word_count

FORM_RULES_VERSION = "form-1.0.0"


@dataclass(frozen=True)
class FormResult:
    band: int
    max_band: int
    word_count: int
    issues: list[str] = field(default_factory=list)
    warnings: list[str] = field(default_factory=list)

    @property
    def gates_item_to_zero(self) -> bool:
        return self.band == 0


def summarize_written_text_form(text: str) -> FormResult:
    n = word_count(text)
    issues: list[str] = []
    warnings: list[str] = []
    if n < 5:
        issues.append("tooFewWords")
    if n > 75:
        issues.append("tooManyWords")
    if len(sentences(text)) > 1:
        issues.append("notOneSentence")
    if is_all_caps(text):
        issues.append("allCapitals")
    if n > 0 and not re.search(r"[.!?][\"”’)]?\s*$", text.strip()):
        warnings.append("missingTerminalPunctuation")
    return FormResult(0 if issues else 1, 1, n, issues, warnings)


def _banded(text: str, full: tuple[int, int], partial: tuple[int, int]) -> FormResult:
    n = word_count(text)
    issues: list[str] = []
    warnings: list[str] = []
    if n < partial[0]:
        issues.append("tooFewWords")
    if n > partial[1]:
        issues.append("tooManyWords")
    if is_all_caps(text):
        issues.append("allCapitals")
    if n > 0 and not has_punctuation(text):
        issues.append("noPunctuation")
    if n > 0 and is_bullets_only(text):
        issues.append("bulletsOnly")
    ss = sentences(text)
    if len(ss) >= 3 and sum(word_count(s) for s in ss) / len(ss) < 5:
        warnings.append("veryShortSentences")
    if issues:
        band = 0
    elif full[0] <= n <= full[1]:
        band = 2
    else:
        band = 1
        if n < full[0]:
            warnings.append("tooFewWords")
        if n > full[1]:
            warnings.append("tooManyWords")
    return FormResult(band, 2, n, issues, warnings)


def write_essay_form(text: str) -> FormResult:
    return _banded(text, (200, 300), (120, 380))


def summarize_spoken_text_form(text: str) -> FormResult:
    return _banded(text, (50, 70), (40, 100))


def spelling_band(errors: int) -> int:
    if errors < 0:
        raise ValueError(errors)
    return 2 if errors == 0 else 1 if errors == 1 else 0
