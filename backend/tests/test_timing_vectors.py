"""Shared exam-timing vectors (same file as the Dart ExamSession tests)."""

import json
from datetime import UTC, datetime, timedelta
from pathlib import Path

import pytest

from app.modules.exam_engine import GRACE, EngineState, ExamRuleViolation
from app.spec import ITEM_SECONDS, TASK_SECTION

VEC = json.loads(
    (
        Path(__file__).resolve().parents[2] / "packages/pte_core/test/vectors/exam_timing.json"
    ).read_text()
)
T0 = datetime(2026, 1, 1, 9, tzinfo=UTC)


def test_grace_matches():
    assert timedelta(seconds=VEC["grace_seconds"]) == GRACE


@pytest.mark.parametrize("sc", VEC["scenarios"], ids=[s["name"] for s in VEC["scenarios"]])
def test_scenario(sc):
    types = sc["slots"]
    e = EngineState(
        sections=[TASK_SECTION[t] for t in types],
        section_seconds=sc["section_seconds"],
        item_seconds=[ITEM_SECONDS.get(t) for t in types],
        grace=timedelta(seconds=sc.get("grace_seconds", VEC["grace_seconds"])),
    )
    unanswered = set(range(len(types)))
    for st in sc["steps"]:
        now = T0 + timedelta(seconds=st["at"])
        if st["op"] == "start":
            e.start(now)
        elif st["op"] == "submit":
            if st["ok"]:
                e.accept(st["seq"], now)
                unanswered.discard(st["seq"])
            else:
                with pytest.raises(ExamRuleViolation):
                    e.accept(st["seq"], now)
        else:
            e.enforce_deadlines(now)
            if "current_seq" in st:
                assert (None if e.submitted else e.current_seq) == st["current_seq"], st
            if "status" in st:
                assert ("submitted" if e.submitted else "inProgress") == st["status"], st
            if "remaining" in st:
                assert int(e.remaining(now).total_seconds()) == st["remaining"], st
            if "item_remaining" in st:
                ir = e.item_remaining(now)
                assert (None if ir is None else int(ir.total_seconds())) == st["item_remaining"], st
            for s in st.get("unanswered_includes", []):
                assert s in unanswered, st
