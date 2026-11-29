"""backend/app/spec.py must match the shared task catalogue (TD-13)."""

import json
from pathlib import Path

from app.spec import ITEM_SECONDS, SILENCE_RULE_TASKS, TASK_ORDER, TASK_SECTION

CAT = json.loads(
    (
        Path(__file__).resolve().parents[2] / "packages/pte_core/test/vectors/task_catalogue.json"
    ).read_text()
)


def test_task_names_sections_and_order():
    tasks = CAT["tasks"]
    assert [t["type"] for t in tasks] == list(TASK_SECTION)
    for t in tasks:
        assert TASK_SECTION[t["type"]] == t["section"], t["type"]
        assert TASK_ORDER[t["type"]] == t["order"], t["type"]


def test_item_timers_and_silence_rule():
    for t in CAT["tasks"]:
        assert ITEM_SECONDS.get(t["type"]) == t["item_seconds"], t["type"]
        assert (t["type"] in SILENCE_RULE_TASKS) == t["silence_rule"], t["type"]
