import pytest
from conftest import MCSA, OTHER_STUDENT, REVIEWER, RO, STUDENT, SWT, publish
from sqlalchemy import text

from app.db import get_engine

SECONDS = {"speakingWriting": 600, "reading": 1800}


@pytest.fixture
def form_id(client):
    ids = [publish(client, b) for b in (SWT, RO, MCSA)]
    # official order: SWT (S&W), then Reading: reorderParagraphs before MCSA
    r = client.post(
        "/v1/admin/test-forms",
        json={"name": "mini", "section_seconds": SECONDS, "item_ids": ids},
        headers=REVIEWER,
    )
    assert r.status_code == 201, r.text
    return r.json()["id"]


def start(client, form_id, headers=STUDENT):
    r = client.post(f"/v1/exam-attempts?test_form_id={form_id}", headers=headers)
    assert r.status_code == 201, r.text
    return r.json()


def answer(client, attempt_id, seq, response, key, headers=STUDENT):
    return client.post(
        f"/v1/exam-attempts/{attempt_id}/responses",
        json={"seq": seq, "response": response},
        headers={**headers, "Idempotency-Key": key},
    )


def test_form_must_follow_official_order(client):
    ids = [publish(client, b) for b in (MCSA, SWT)]
    r = client.post(
        "/v1/admin/test-forms",
        json={"name": "bad", "section_seconds": SECONDS, "item_ids": ids},
        headers=REVIEWER,
    )
    assert r.status_code == 422


def test_exam_payload_never_contains_answers(client, form_id):
    a = start(client, form_id)
    seen = [a["current"]]
    for seq, resp in enumerate([{"text": "x"}, {"order": ["P1"]}]):
        seen.append(answer(client, a["id"], seq, resp, f"k{seq}").json()["current"])
    for item in seen:
        assert set(item) == {"seq", "task_type", "section", "content"}
        assert "answer_key" not in str(item) and "explanation" not in str(item)


def test_strict_order_and_no_going_back(client, form_id):
    a = start(client, form_id)
    assert answer(client, a["id"], 1, {}, "k1").status_code == 409
    assert answer(client, a["id"], 0, {"text": "x"}, "k0").status_code == 200
    assert answer(client, a["id"], 0, {"text": "again"}, "k0b").status_code == 409


def test_idempotent_network_retry(client, form_id):
    a = start(client, form_id)
    r1 = answer(client, a["id"], 0, {"text": "x"}, "same")
    r2 = answer(client, a["id"], 0, {"text": "x"}, "same")
    assert r1.status_code == r2.status_code == 200
    assert r2.json()["current"]["seq"] == 1


def test_section_clock_starts_when_reached(client, clock, form_id):
    a = start(client, form_id)
    assert a["section_remaining_seconds"] == 600
    clock.advance(minutes=4)
    r = answer(client, a["id"], 0, {"text": "x"}, "k0").json()
    assert r["current"]["section"] == "reading"
    assert r["section_remaining_seconds"] == 1800


def test_expiry_skips_and_server_is_authority(client, clock, form_id):
    a = start(client, form_id)
    clock.advance(minutes=11)  # client was offline; S&W expired
    r = client.get(f"/v1/exam-attempts/{a['id']}", headers=STUDENT).json()
    assert r["current"]["seq"] == 1
    assert r["section_remaining_seconds"] == 1800 - 60  # reading began at the deadline
    assert answer(client, a["id"], 0, {"text": "late"}, "late").status_code == 409


def test_other_students_cannot_see_attempt(client, form_id):
    a = start(client, form_id)
    assert client.get(f"/v1/exam-attempts/{a['id']}", headers=OTHER_STUDENT).status_code == 404


def test_report_scores_after_submission(client, clock, form_id):
    a = start(client, form_id)
    assert client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).status_code == 409
    answer(client, a["id"], 0, {"text": "Scooters promised cleaner travel but need rules."}, "k0")
    answer(client, a["id"], 1, {"order": ["P1", "P3", "P2"]}, "k1")
    done = answer(client, a["id"], 2, {"selected": "B"}, "k2").json()
    assert done["status"] == "submitted" and done["current"] is None
    rep = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).json()
    assert rep["estimate"] is None and "not Pearson" in rep["notice"]
    by_seq = {r["seq"]: r for r in rep["items"]}
    assert by_seq[0]["incomplete"] is True and by_seq[0]["points"] == 1  # SWT Form only
    assert (by_seq[1]["points"], by_seq[1]["max_points"]) == (0, 2)
    assert (by_seq[2]["points"], by_seq[2]["max_points"]) == (1, 1)
    # Report is stable on re-fetch (no double scoring).
    again = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).json()
    assert again["items"] == rep["items"]


def test_finish_early_leaves_rest_unanswered(client, form_id):
    a = start(client, form_id)
    client.post(f"/v1/exam-attempts/{a['id']}/finish", headers=STUDENT)
    rep = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT).json()
    assert [r["answered"] for r in rep["items"]] == [False, False, False]


def test_scores_are_append_only_in_database(client, clock, form_id):
    a = start(client, form_id)
    client.post(f"/v1/exam-attempts/{a['id']}/finish", headers=STUDENT)
    answer_free = client.get(f"/v1/exam-attempts/{a['id']}/report", headers=STUDENT)
    assert answer_free.status_code == 200
    with pytest.raises(Exception, match="append-only"), get_engine().begin() as c:
        c.execute(
            text(
                "INSERT INTO app_user (id, auth_subject, ui_locale, explanation_locale, "
                "pronunciation_variety) VALUES (gen_random_uuid(), 'x', 'en', 'en', "
                "'en-US')"
            )
        )
        uid = c.execute(text("SELECT id FROM app_user WHERE auth_subject='x'")).scalar()
        c.execute(
            text(
                "INSERT INTO consent_record (id, user_id, purpose, version, granted) "
                "VALUES (gen_random_uuid(), :u, 'terms', 'v1', true)"
            ),
            {"u": uid},
        )
        c.execute(text("UPDATE consent_record SET granted=false"))


def test_forms_listing_and_active_attempt(client, clock, form_id):
    forms = client.get("/v1/exam-attempts/forms", headers=STUDENT).json()
    assert [f["total_items"] for f in forms] == [3]
    assert client.get("/v1/exam-attempts/active", headers=STUDENT).json() is None
    a = start(client, form_id)
    act = client.get("/v1/exam-attempts/active", headers=STUDENT).json()
    assert act["id"] == a["id"] and act["current"]["seq"] == 0
    assert client.get("/v1/exam-attempts/active", headers=OTHER_STUDENT).json() is None
    clock.advance(hours=3)  # everything expires -> no longer active
    act = client.get("/v1/exam-attempts/active", headers=STUDENT).json()
    assert act["status"] == "submitted"
    assert client.get("/v1/exam-attempts/active", headers=STUDENT).json() is None
