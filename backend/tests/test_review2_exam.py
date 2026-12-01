"""Review 2: D-18 (submit grace as network tolerance only, strict mode) and
D-19 (read-only GETs, explicit idempotent finalisation)."""

from concurrent.futures import ThreadPoolExecutor

import pytest
from conftest import MCSA, OTHER_STUDENT, REVIEWER, RO, STUDENT, SWT, publish
from sqlalchemy import text

from app.config import Settings, get_settings
from app.db import get_engine

SECONDS = {"speakingWriting": 600, "reading": 1800}  # SWT item timer is also 600 s


@pytest.fixture
def form_id(client):
    ids = [publish(client, b) for b in (SWT, RO, MCSA)]
    r = client.post(
        "/v1/admin/test-forms",
        json={"name": "mini", "section_seconds": SECONDS, "item_ids": ids},
        headers=REVIEWER,
    )
    return r.json()["id"]


def start(client, form_id, headers=STUDENT):
    r = client.post(f"/v1/exam-attempts?test_form_id={form_id}", headers=headers)
    assert r.status_code == 201, r.text
    return r.json()


def answer(client, attempt_id, seq, response, key, extra=None):
    return client.post(
        f"/v1/exam-attempts/{attempt_id}/responses",
        json={"seq": seq, "response": response, **(extra or {})},
        headers={**STUDENT, "Idempotency-Key": key},
    )


def strict(client, grace=0):
    s = Settings(exam_submit_grace_seconds=grace)
    client.app.dependency_overrides[get_settings] = lambda: s


def db_row(attempt_id):
    with get_engine().begin() as c:
        row = c.execute(
            text(
                "SELECT status, current_seq, section_deadlines::text, item_deadlines::text, "
                "submitted_at, submit_grace_seconds FROM exam_attempt WHERE id = :a"
            ),
            {"a": attempt_id},
        ).one()
        scores = c.execute(
            text(
                "SELECT count(*) FROM item_score s JOIN item_response r ON r.id = s.response_id "
                "WHERE r.attempt_id = :a"
            ),
            {"a": attempt_id},
        ).scalar()
        responses = c.execute(
            text("SELECT count(*) FROM item_response WHERE attempt_id = :a"), {"a": attempt_id}
        ).scalar()
    return tuple(row), scores, responses


# ============================================================ D-18 grace
def test_default_grace_is_5s_and_reported(client, form_id):
    a = start(client, form_id)
    assert a["submit_grace_seconds"] == 5


def test_delayed_request_inside_grace_is_accepted(client, clock, form_id):
    a = start(client, form_id)
    clock.advance(seconds=600 + 4)  # arrived 4 s after the SWT deadline
    r = answer(client, a["id"], 0, {"text": "A frozen draft."}, "k0")
    assert r.status_code == 200 and r.json()["current"]["seq"] == 1


def test_delayed_request_after_grace_is_rejected(client, clock, form_id):
    a = start(client, form_id)
    clock.advance(seconds=600 + 5)
    r = answer(client, a["id"], 0, {"text": "too late"}, "k0")
    assert r.status_code == 409
    assert db_row(a["id"])[2] == 0  # nothing stored


def test_strict_mode_zero_grace_rejects_at_the_deadline(client, clock, form_id):
    strict(client, 0)
    a = start(client, form_id)
    assert a["submit_grace_seconds"] == 0
    clock.advance(seconds=599)
    assert answer(client, a["id"], 0, {"text": "in time"}, "k0").status_code == 200
    b = start(client, form_id, headers=OTHER_STUDENT)
    clock.advance(seconds=600)
    late = client.post(
        f"/v1/exam-attempts/{b['id']}/responses",
        json={"seq": 0, "response": {"text": "at deadline"}},
        headers={**OTHER_STUDENT, "Idempotency-Key": "kb"},
    )
    assert late.status_code == 409


def test_grace_is_snapshotted_per_attempt(client, clock, form_id):
    a = start(client, form_id)  # started with the default 5 s
    strict(client, 0)  # configuration changes mid-attempt
    clock.advance(seconds=603)
    assert answer(client, a["id"], 0, {"text": "draft"}, "k0").status_code == 200


def test_grace_does_not_extend_the_next_item(client, clock, form_id):
    """A grace-window answer must not give the next question extra time: the
    next item starts at the previous deadline, not at the late arrival."""
    a = start(client, form_id)
    clock.advance(seconds=604)
    r = answer(client, a["id"], 0, {"text": "draft"}, "k0").json()
    # Reading section started at the SWT deadline (t=600), 4 s ago.
    assert r["section_remaining_seconds"] == 1800 - 4


def test_client_supplied_times_are_ignored(client, clock, form_id):
    """Clock manipulation: the server never trusts a client timestamp."""
    a = start(client, form_id)
    clock.advance(seconds=700)
    r = answer(
        client,
        a["id"],
        0,
        {"text": "x"},
        "k0",
        extra={"client_time": "2026-01-01T09:00:01Z", "submitted_at": "2000-01-01T00:00:00Z"},
    )
    assert r.status_code == 409


def test_duplicate_submissions_store_one_response(client, clock, form_id):
    a = start(client, form_id)
    clock.advance(seconds=602)
    first = answer(client, a["id"], 0, {"text": "draft"}, "k0")
    clock.advance(seconds=10)  # retry after the grace window (lost response)
    retry = answer(client, a["id"], 0, {"text": "draft"}, "k0")
    assert first.status_code == retry.status_code == 200
    assert db_row(a["id"])[2] == 1


def test_answer_cannot_be_replaced_after_acceptance(client, form_id):
    a = start(client, form_id)
    assert answer(client, a["id"], 0, {"text": "first"}, "k0").status_code == 200
    assert answer(client, a["id"], 0, {"text": "replaced"}, "k-other").status_code == 409
    with get_engine().begin() as c:
        stored = c.execute(
            text("SELECT response FROM item_response WHERE attempt_id = :a AND seq = 0"),
            {"a": a["id"]},
        ).scalar()
    assert stored == {"text": "first"}


def test_network_interruption_past_grace_leaves_item_unanswered(client, clock, form_id):
    a = start(client, form_id)
    clock.advance(hours=3)  # client offline; its auto-submit never arrived
    assert answer(client, a["id"], 0, {"text": "late"}, "k0").status_code == 409
    client.post(f"/v1/exam-attempts/{a['id']}/finalize", headers=STUDENT)
    rep = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).json()
    assert [r["scoring_status"] for r in rep["items"]] == ["unanswered"] * 3


# ============================================================ D-19
def test_gets_have_no_side_effects_on_an_expired_attempt(client, clock, form_id):
    a = start(client, form_id)
    answer(client, a["id"], 0, {"text": "A summary sentence."}, "k0")
    before = db_row(a["id"])
    clock.advance(hours=3)
    s = client.get(f"/v1/exam-attempts/{a['id']}", headers=STUDENT).json()
    assert s["status"] == "ended" and s["current"] is None
    assert client.get("/v1/exam-attempts/active", headers=STUDENT).json()["status"] == "ended"
    assert client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).status_code == 409
    assert db_row(a["id"]) == before  # status, seq, deadlines, scores, responses unchanged


def test_finalize_refuses_a_running_attempt(client, form_id):
    a = start(client, form_id)
    r = client.post(f"/v1/exam-attempts/{a['id']}/finalize", headers=STUDENT)
    assert r.status_code == 409
    assert db_row(a["id"])[0][0] == "in_progress"


def test_finalize_and_report_check_ownership(client, clock, form_id):
    a = start(client, form_id)
    clock.advance(hours=3)
    for method, path in (("post", "finalize"), ("get", "report"), ("get", "")):
        r = getattr(client, method)(
            f"/v1/exam-attempts/{a['id']}/{path}".rstrip("/"), headers=OTHER_STUDENT
        )
        assert r.status_code == 404
    assert db_row(a["id"])[0][0] == "in_progress"  # foreign calls changed nothing


def test_finalize_is_idempotent_after_finish(client, form_id):
    a = start(client, form_id)
    answer(client, a["id"], 0, {"text": "A summary sentence."}, "k0")
    client.post(f"/v1/exam-attempts/{a['id']}/finish", headers=STUDENT)
    snap = db_row(a["id"])
    for _ in range(3):
        r = client.post(f"/v1/exam-attempts/{a['id']}/finalize", headers=STUDENT)
        assert r.status_code == 200 and r.json()["status"] == "scored"
    assert db_row(a["id"]) == snap


def test_expiry_and_finish_treat_unanswered_items_identically(client, clock, form_id):
    def run(headers, end):
        a = start(client, form_id, headers=headers)
        client.post(
            f"/v1/exam-attempts/{a['id']}/responses",
            json={"seq": 0, "response": {"text": "A summary sentence."}},
            headers={**headers, "Idempotency-Key": f"k-{end}"},
        )
        if end == "finish":
            client.post(f"/v1/exam-attempts/{a['id']}/finish", headers=headers)
        else:
            clock.advance(hours=3)
            client.post(f"/v1/exam-attempts/{a['id']}/finalize", headers=headers)
        rep = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=headers).json()
        return [(r["scoring_status"], r["points"], r["max_points"]) for r in rep["items"]], rep[
            "objective_totals"
        ]

    assert run(STUDENT, "finish") == run(OTHER_STUDENT, "expiry")


def test_concurrent_finalize_and_late_answer_are_serialised(client, clock, form_id):
    a = start(client, form_id)
    answer(client, a["id"], 0, {"text": "A summary sentence."}, "k0")
    clock.advance(hours=3)

    def call(i):
        if i % 2:
            return client.post(f"/v1/exam-attempts/{a['id']}/finalize", headers=STUDENT)
        return answer(client, a["id"], 1, {"order": ["P1", "P2", "P3"]}, f"late-{i}")

    with ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(call, range(8)))
    assert {r.status_code for r in results} <= {200, 409}
    _, scores, responses = db_row(a["id"])
    assert (scores, responses) == (1, 1)  # late answers never stored; scored once
