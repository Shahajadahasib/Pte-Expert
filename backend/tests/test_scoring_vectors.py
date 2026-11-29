"""Runs the shared conformance vectors from packages/pte_core against the Python engine."""

import json
from pathlib import Path

import pytest

from app.scoring import form_rules as fr
from app.scoring import objective as ob
from app.scoring.text import word_count

VEC = Path(__file__).resolve().parents[2] / "packages/pte_core/test/vectors"
OBJ = json.loads((VEC / "objective_scoring.json").read_text())
FORM = json.loads((VEC / "form_rules.json").read_text())


def cases(group):
    return [pytest.param(c, id=f"{group}:{c['name']}") for c in OBJ[group]]


def test_versions_match():
    assert OBJ["version"] == ob.OBJECTIVE_RULES_VERSION
    assert FORM["version"] == fr.FORM_RULES_VERSION


@pytest.mark.parametrize("c", cases("single_answer"))
def test_single(c):
    r = ob.score_single_answer(c["selected"], c["correct"])
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("multiple_answers"))
def test_multiple(c):
    r = ob.score_multiple_answers(c["selected"], c["correct"])
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("choice_blanks"))
def test_choice_blanks(c):
    r = ob.score_choice_blanks(c["responses"], c["keys"])
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("typed_blanks"))
def test_typed_blanks(c):
    r = ob.score_typed_blanks(c["responses"], c["keys"])
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("reorder"))
def test_reorder(c):
    r = ob.score_reorder(c["response"], c["key"])
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("highlight_incorrect_words"))
def test_hiw(c):
    r = ob.score_highlight_incorrect_words(c["highlighted"], c["errors"])
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("write_from_dictation"))
def test_wfd(c):
    r = ob.score_write_from_dictation(c["response"], c["reference"], c.get("variants"))
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("write_from_dictation_ordered"))
def test_wfd_ordered(c):
    r = ob.score_write_from_dictation_ordered(c["response"], c["reference"], c.get("variants"))
    assert (r.points, r.max_points) == (c["points"], c["max"])


@pytest.mark.parametrize("c", cases("answer_short_question"))
def test_asq(c):
    r = ob.score_answer_short_question(c["transcript"], c["accepted"], c["distractors"])
    assert r.points == c["points"]


@pytest.mark.parametrize("c", [pytest.param(c, id=c["name"]) for c in FORM["cases"]])
def test_form(c):
    g = c.get("generate")
    text = c["text"] if g is None else " ".join(["word"] * g["count"]) + g["suffix"]
    if c["task"] == "count":
        assert word_count(text) == c["count"]
        return
    fn = {
        "swt": fr.summarize_written_text_form,
        "we": fr.write_essay_form,
        "sst": fr.summarize_spoken_text_form,
    }[c["task"]]
    r = fn(text)
    assert r.band == c["band"]
    if "issues" in c:
        assert r.issues == c["issues"]
    if "warnings" in c:
        assert r.warnings == c["warnings"]


def test_mcma_exhaustive_floor_zero():
    opts = "ABCDE"
    key = {"B", "D"}
    for mask in range(1 << 5):
        sel = {o for i, o in enumerate(opts) if mask >> i & 1}
        expected = max(len(sel & key) - len(sel - key), 0)
        assert ob.score_multiple_answers(sel, key).points == expected


def test_no_penalty_types_never_drop_with_wrong_input():
    keys = [["a"], ["b"]]
    assert (
        ob.score_choice_blanks(["a", "zzz"], keys).points
        == ob.score_choice_blanks(["a", None], keys).points
    )
    assert (
        ob.score_typed_blanks(["a", "zzz"], keys).points
        == ob.score_typed_blanks(["a", None], keys).points
    )
    assert ob.score_write_from_dictation("the cat sat junk junk", "the cat sat").points == 3
    assert ob.score_reorder(["A", "B", "X"], ["A", "B", "C"]).points == 1
