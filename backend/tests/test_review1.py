"""Regression tests for ChatGPT Review 1 (R3, R5, R6, R7)."""

from concurrent.futures import ThreadPoolExecutor

import pytest
from conftest import MCSA, REVIEWER, RO, STUDENT, SWT, publish
from sqlalchemy import text

from app.db import get_engine

SECONDS = {"speakingWriting": 600, "reading": 1800}


@pytest.fixture
def form_id(client):
    ids = [publish(client, b) for b in (SWT, RO, MCSA)]
    r = client.post(
        "/v1/admin/test-forms",
        json={"name": "mini", "section_seconds": SECONDS, "item_ids": ids},
        headers=REVIEWER,
    )
    return r.json()["id"]


def start(client, form_id):
    return client.post(f"/v1/exam-attempts?test_form_id={form_id}", headers=STUDENT).json()


def answer(client, attempt_id, seq, response, key):
    return client.post(
        f"/v1/exam-attempts/{attempt_id}/responses",
        json={"seq": seq, "response": response},
        headers={**STUDENT, "Idempotency-Key": key},
    )


def score_rows(attempt_id) -> int:
    with get_engine().begin() as c:
        return c.execute(
            text(
                "SELECT count(*) FROM item_score s JOIN item_response r ON r.id = s.response_id "
                "WHERE r.attempt_id = :a"
            ),
            {"a": attempt_id},
        ).scalar()


# ---------------------------------------------------------------- R3
def test_r3_concurrent_finalize_scores_exactly_once(client, clock, form_id):
    # Since Review 2 (D-19) finalisation is the explicit POST /finalize; the
    # concurrency guarantee is now tested on that operation.
    a = start(client, form_id)
    answer(client, a["id"], 0, {"text": "A summary sentence about scooters."}, "k0")
    answer(client, a["id"], 1, {"order": ["P1", "P2", "P3"]}, "k1")
    clock.advance(hours=3)  # expired; nobody has observed it yet
    url = f"/v1/exam-attempts/{a['id']}/finalize"
    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(lambda _: client.post(url, headers=STUDENT), range(8)))
    assert {r.status_code for r in results} == {200}
    assert {r.json()["status"] for r in results} == {"scored"}
    assert score_rows(a["id"]) == 2  # two answers, each scored once


def test_r3_database_rejects_a_second_score_for_same_rules_version(client, form_id):
    b = start(client, form_id)
    answer(client, b["id"], 0, {"text": "A summary sentence."}, "kb")
    client.post(f"/v1/exam-attempts/{b['id']}/finish", headers=STUDENT)
    assert score_rows(b["id"]) == 1
    with (
        pytest.raises(Exception, match="uq_item_score_response_version"),
        get_engine().begin() as c,
    ):
        c.execute(
            text(
                "INSERT INTO item_score (id, response_id, points, max_points, gated, details, "
                "rules_version) SELECT gen_random_uuid(), s.response_id, 0, 0, false, '{}', "
                "s.rules_version FROM item_score s LIMIT 1"
            )
        )


# ---------------------------------------------------------------- R5
def test_r5_unanswered_keep_their_maximum_and_totals_count_them(client, form_id):
    a = start(client, form_id)
    answer(client, a["id"], 0, {"text": "A summary sentence about scooters."}, "k0")
    client.post(f"/v1/exam-attempts/{a['id']}/finish", headers=STUDENT)
    rep = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).json()
    rows = {r["seq"]: r for r in rep["items"]}
    assert (rows[1]["scoring_status"], rows[1]["max_points"]) == ("unanswered", 2)  # RO
    assert (rows[2]["scoring_status"], rows[2]["max_points"]) == ("unanswered", 1)  # MCSA
    assert rows[0]["scoring_status"] == "form_only"  # excluded from objective totals
    assert rep["objective_totals"] == {"points": 0, "max_points": 3, "items_counted": 2}


def test_r5_malformed_answer_is_invalid_not_scored(client, form_id):
    a = start(client, form_id)
    answer(client, a["id"], 0, {"text": "A summary sentence."}, "k0")
    answer(client, a["id"], 1, {"order": 5}, "k1")  # not a list
    client.post(f"/v1/exam-attempts/{a['id']}/finish", headers=STUDENT)
    rep = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).json()
    ro = rep["items"][1]
    assert (ro["scoring_status"], ro["points"], ro["max_points"]) == ("invalid", 0, 2)
    assert rep["objective_totals"]["max_points"] == 3


# ---------------------------------------------------------------- R6
def test_r6_identical_retry_after_expiry_returns_current_state(client, clock, form_id):
    a = start(client, form_id)
    first = answer(client, a["id"], 0, {"text": "x"}, "same")
    assert first.json()["current"]["seq"] == 1
    clock.advance(hours=3)
    retry = answer(client, a["id"], 0, {"text": "x"}, "same")
    assert retry.status_code == 200
    body = retry.json()
    assert body["current"] is None and body["status"] == "scored"  # not the stale view


# ---------------------------------------------------------------- R7
WFD = {
    "public_code": "wfd-0001",
    "task_type": "writeFromDictation",
    "content": {"note": "audio to be attached"},
    "answer_key": {"reference": "The library will close early on Friday."},
    "licence": {"kind": "original"},
}


def test_r7_oversized_practice_answer_is_rejected(client):
    item_id = publish(client, WFD)
    ok = client.post(
        f"/v1/practice/items/{item_id}/responses",
        json={"response": {"text": "The library will close early on Friday."}},
        headers=STUDENT,
    )
    assert ok.status_code == 201
    assert ok.json()["details"]["order_sensitive_points"] == 7
    huge = client.post(
        f"/v1/practice/items/{item_id}/responses",
        json={"response": {"text": "word " * 5000}},
        headers=STUDENT,
    )
    assert huge.status_code == 422


def test_r7_oversized_exam_answer_is_rejected_and_not_accepted(client, form_id):
    a = start(client, form_id)
    r = answer(client, a["id"], 0, {"text": "x" * 50_000}, "big")
    assert r.status_code == 422
    state = client.get(f"/v1/exam-attempts/{a['id']}", headers=STUDENT).json()
    assert state["current"]["seq"] == 0  # still on the same question


# ---------------------------------------------------------------- R4
def test_r4_dev_tokens_without_expiry_are_rejected(client):
    import os

    import jwt

    no_exp = jwt.encode({"sub": "x"}, os.environ["PTE_DEV_JWT_SECRET"], algorithm="HS256")
    r = client.get("/v1/me", headers={"Authorization": f"Bearer {no_exp}"})
    assert r.status_code == 401
