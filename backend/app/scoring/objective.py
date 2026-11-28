"""Published objective scoring rules (PTE Academic Score Guide, July 2025).

Mirrors packages/pte_core/lib/src/scoring/objective.dart. Any change must keep
both engines passing packages/pte_core/test/vectors/objective_scoring.json.
"""

from __future__ import annotations

from collections import Counter
from collections.abc import Iterable, Mapping, Sequence
from dataclasses import dataclass, field
from itertools import pairwise

from .text import normalise_token, normalised_words

OBJECTIVE_RULES_VERSION = "objective-1.0.0"


@dataclass(frozen=True)
class ObjectiveScore:
    points: int
    max_points: int
    correct_units: list = field(default_factory=list)
    incorrect_units: list = field(default_factory=list)
    missed_units: list = field(default_factory=list)


def _floor0(v: int) -> int:
    return max(v, 0)


def score_single_answer(selected: str | None, correct: str) -> ObjectiveScore:
    ok = selected is not None and selected == correct
    return ObjectiveScore(
        points=1 if ok else 0,
        max_points=1,
        correct_units=[correct] if ok else [],
        incorrect_units=[selected] if (not ok and selected is not None) else [],
        missed_units=[] if ok else [correct],
    )


def score_multiple_answers(selected: Iterable[str], correct: Iterable[str]) -> ObjectiveScore:
    sel, key = set(selected), set(correct)
    if not key:
        raise ValueError("correct must not be empty")
    hits, wrong = sel & key, sel - key
    return ObjectiveScore(
        points=_floor0(len(hits) - len(wrong)),
        max_points=len(key),
        correct_units=sorted(hits),
        incorrect_units=sorted(wrong),
        missed_units=sorted(key - sel),
    )


def _check_len(a: int, b: int) -> None:
    if a != b:
        raise ValueError(f"responses ({a}) and keys ({b}) differ in length")


def score_choice_blanks(
    responses: Sequence[str | None], keys: Sequence[Iterable[str]]
) -> ObjectiveScore:
    _check_len(len(responses), len(keys))
    correct, incorrect, missed = [], [], []
    for i, (r, k) in enumerate(zip(responses, keys, strict=True)):
        if r is not None and r in set(k):
            correct.append(i)
        else:
            missed.append(i)
            if r is not None:
                incorrect.append(i)
    return ObjectiveScore(len(correct), len(keys), correct, incorrect, missed)


def score_typed_blanks(
    responses: Sequence[str | None], keys: Sequence[Iterable[str]]
) -> ObjectiveScore:
    _check_len(len(responses), len(keys))
    correct, incorrect, missed = [], [], []
    for i, (r, k) in enumerate(zip(responses, keys, strict=True)):
        accepted = {normalise_token(x) for x in k}
        if r is not None and normalise_token(r) in accepted:
            correct.append(i)
        else:
            missed.append(i)
            if r is not None and r.strip():
                incorrect.append(i)
    return ObjectiveScore(len(correct), len(keys), correct, incorrect, missed)


def score_reorder(response: Sequence[str], key: Sequence[str]) -> ObjectiveScore:
    if len(key) < 2:
        raise ValueError("key needs at least 2 paragraphs")
    if len(set(key)) != len(key):
        raise ValueError("paragraph ids must be unique")
    key_pairs = {(key[i], key[i + 1]) for i in range(len(key) - 1)}
    given = {(response[i], response[i + 1]) for i in range(len(response) - 1)}
    correct = [f"{a}>{b}" for a, b in pairwise(response) if (a, b) in key_pairs]
    incorrect = [f"{a}>{b}" for a, b in pairwise(response) if (a, b) not in key_pairs]
    missed = [f"{a}>{b}" for a, b in sorted(key_pairs - given)]
    return ObjectiveScore(len(correct), len(key) - 1, correct, incorrect, missed)


def score_highlight_incorrect_words(
    highlighted: Iterable[int], error_indices: Iterable[int]
) -> ObjectiveScore:
    sel, errs = set(highlighted), set(error_indices)
    if not errs:
        raise ValueError("error_indices must not be empty")
    hits, wrong = sel & errs, sel - errs
    return ObjectiveScore(
        points=_floor0(len(hits) - len(wrong)),
        max_points=len(errs),
        correct_units=sorted(hits),
        incorrect_units=sorted(wrong),
        missed_units=sorted(errs - sel),
    )


def score_write_from_dictation(
    response: str,
    reference: str,
    accepted_variants: Mapping[str, Iterable[str]] | None = None,
) -> ObjectiveScore:
    ref = normalised_words(reference)
    if not ref:
        raise ValueError("reference must contain words")
    pool = Counter(normalised_words(response))
    variants = {
        normalise_token(k): {normalise_token(v) for v in vs}
        for k, vs in (accepted_variants or {}).items()
    }
    correct, missed = [], []
    for i, w in enumerate(ref):
        # Same candidate order as Dart: the reference word first, then variants.
        candidates = [w, *sorted(variants.get(w, set()) - {w})]
        match = next((c for c in candidates if pool[c] > 0), None)
        if match is not None:
            pool[match] -= 1
            correct.append(i)
        else:
            missed.append(i)
    extras = [w for w, n in pool.items() for _ in range(n)]
    return ObjectiveScore(len(correct), len(ref), correct, extras, missed)


def score_answer_short_question(
    transcript: str, accepted_answers: Sequence[str], distractors: Sequence[str] = ()
) -> ObjectiveScore:
    t = normalised_words(transcript)

    def contains(phrase: str) -> bool:
        p = normalised_words(phrase)
        if not p or len(p) > len(t):
            return False
        return any(t[i : i + len(p)] == p for i in range(len(t) - len(p) + 1))

    hit = [a for a in accepted_answers if contains(a)]
    hedged = [d for d in distractors if contains(d)]
    ok = bool(hit) and not hedged
    return ObjectiveScore(1 if ok else 0, 1, hit, hedged, [])
