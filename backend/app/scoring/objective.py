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

# 1.1.0: added the order-sensitive Write from Dictation variant (D-08).
OBJECTIVE_RULES_VERSION = "objective-1.1.0"

WFD_ASSUMPTION_NOTE = (
    "Pearson awards one point per correct word spelled correctly but does not "
    "publish how word order is matched. We show two results: 'words correct' "
    "(order ignored) and 'words in order' (longest in-order match). Neither is "
    "claimed to reproduce Pearson's scoring."
)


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


def score_write_from_dictation_ordered(
    response: str,
    reference: str,
    accepted_variants: Mapping[str, Iterable[str]] | None = None,
) -> ObjectiveScore:
    """Order-sensitive WFD variant (D-08): longest in-order match of reference
    words. [ASSUMPTION S1] One of two reported results; see WFD_ASSUMPTION_NOTE."""
    ref = normalised_words(reference)
    if not ref:
        raise ValueError("reference must contain words")
    res = normalised_words(response)
    variants = {
        normalise_token(k): {normalise_token(v) for v in vs}
        for k, vs in (accepted_variants or {}).items()
    }

    def same(r: str, w: str) -> bool:
        return r == w or w in variants.get(r, set())

    n, m = len(ref), len(res)
    dp = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(n - 1, -1, -1):
        for j in range(m - 1, -1, -1):
            dp[i][j] = (
                dp[i + 1][j + 1] + 1 if same(ref[i], res[j]) else max(dp[i + 1][j], dp[i][j + 1])
            )
    matched: list[int] = []
    i = j = 0
    while i < n and j < m:
        if same(ref[i], res[j]):
            matched.append(i)
            i += 1
            j += 1
        elif dp[i + 1][j] >= dp[i][j + 1]:
            i += 1
        else:
            j += 1
    return ObjectiveScore(len(matched), n, matched, [], [x for x in range(n) if x not in matched])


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
