"""Text rules. Must stay identical to packages/pte_core/lib/src/scoring/text.dart."""

from __future__ import annotations

import re

TEXT_RULES_VERSION = "text-1.0.0"

_WORD = re.compile(r"[A-Za-z0-9]+(?:['’\-][A-Za-z0-9]+)*")
_ABBREVIATIONS = (
    "e.g.",
    "i.e.",
    "etc.",
    "Mr.",
    "Mrs.",
    "Ms.",
    "Dr.",
    "Prof.",
    "vs.",
    "U.S.",
    "U.K.",
    "a.m.",
    "p.m.",
)


def words(text: str) -> list[str]:
    return _WORD.findall(text)


def word_count(text: str) -> int:
    return len(words(text))


def normalise_token(token: str) -> str:
    return token.strip().lower().replace("’", "'")


def normalised_words(text: str) -> list[str]:
    return [normalise_token(w) for w in words(text)]


def is_all_caps(text: str) -> bool:
    letters = re.sub(r"[^A-Za-z]", "", text)
    return len(letters) >= 2 and letters == letters.upper()


def has_punctuation(text: str) -> bool:
    return re.search(r"[.,;:!?]", text) is not None


def is_bullets_only(text: str) -> bool:
    lines = [ln for ln in re.split(r"\r?\n", text) if ln.strip()]
    return bool(lines) and all(re.match(r"^\s*([-*•‣▪]|\d+[.)])\s+", ln) for ln in lines)


def sentences(text: str) -> list[str]:
    t = text.strip()
    if not t:
        return []
    for a in _ABBREVIATIONS:
        t = t.replace(a, a.replace(".", "\u0000"))
    parts = re.split(r"(?<=[.!?])\s+(?=[A-Z0-9\"“(])", t)
    return [p.replace("\u0000", ".").strip() for p in parts if p.strip()]
