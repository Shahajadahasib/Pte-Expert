"""FT2: listening bank validity, exam payload hygiene, interruption flag."""

import json
from pathlib import Path

import pytest
from conftest import EDITOR, REVIEWER, STUDENT, publish

from app.modules.item_validation import validate_item
from app.scoring.dispatch import max_points, score

BANK = json.loads(
    (
        Path(__file__).resolve().parents[2] / "apps/pte_app/assets/content/listening_bank.json"
    ).read_text()
)["items"]


def _perfect(it: dict) -> dict:
    k, t = it["answer_key"], it["type"]
    if t == "listeningFillInBlanks":
        return {"blanks": [b[0] for b in k["blanks"]]}
    if t == "highlightIncorrectWords":
        return {"highlighted": k["errors"]}
    if t == "writeFromDictation":
        return {"text": k["reference"]}
    return {"selected": k["correct"]}


@pytest.mark.parametrize("it", BANK, ids=[i["id"] for i in BANK])
def test_bank_item_is_valid_and_key_scores_full(it):
    assert validate_item(it["type"], it["content"], it["answer_key"]) == []
    assert "transcript" not in it["content"]
    assert it["content"]["audio"]["synthetic"] is True
    assert it["review_status"] == "automated-checks-only"
    if it["type"] == "summarizeSpokenText":
        return
    r = score(it["type"], it["answer_key"], _perfect(it))
    assert r["points"] == r["max_points"] == max_points(it["type"], it["answer_key"])
    assert score(it["type"], it["answer_key"], {})["points"] == 0


def _body(it):
    return {
        "public_code": it["id"],
        "task_type": it["type"],
        "topic": it["topic"],
        "content": it["content"],
        "answer_key": it["answer_key"],
        "explanation": it["explanation"],
        "model_answer": it.get("model_answer"),
        "licence": {"kind": "original"},
    }


@pytest.fixture
def listening_form(client):
    chosen = {}
    for it in BANK:
        chosen.setdefault(it["type"], it)
    order = [
        "summarizeSpokenText",
        "listeningMultipleChoiceMultiple",
        "listeningFillInBlanks",
        "highlightCorrectSummary",
        "listeningMultipleChoiceSingle",
        "selectMissingWord",
        "highlightIncorrectWords",
        "writeFromDictation",
    ]
    ids = [publish(client, _body(chosen[t])) for t in order]
    r = client.post(
        "/v1/admin/test-forms",
        json={"name": "listening", "section_seconds": {"listening": 1500}, "item_ids": ids},
        headers=REVIEWER,
    )
    assert r.status_code == 201, r.text
    return r.json()["id"], [chosen[t] for t in order]


def _answer(client, aid, seq, resp, key):
    return client.post(
        f"/v1/exam-attempts/{aid}/responses",
        json={"seq": seq, "response": resp},
        headers={**STUDENT, "Idempotency-Key": key},
    )


def test_exam_payload_has_audio_but_no_transcript_key_or_explanation(client, listening_form):
    form_id, items = listening_form
    a = client.post(f"/v1/exam-attempts?test_form_id={form_id}", headers=STUDENT).json()
    for seq, it in enumerate(items):
        cur = a["current"]
        text = json.dumps(cur)
        assert cur["content"]["audio"]["uri"].startswith("asset:")
        assert "transcript" not in text and "answer_key" not in text
        assert "explanation" not in text and "corrections" not in text
        if it["type"] == "writeFromDictation":
            assert it["answer_key"]["reference"] not in text
        a = _answer(client, a["id"], seq, {"text": "x"} if seq in (0, 7) else {}, f"k{seq}").json()


def test_interruption_flag_reported_and_flag_only_is_unanswered(client, listening_form):
    form_id, items = listening_form
    a = client.post(f"/v1/exam-attempts?test_form_id={form_id}", headers=STUDENT).json()
    aid = a["id"]
    # SST answered normally.
    _answer(client, aid, 0, {"text": "A summary. " * 10}, "k0")
    # MCMA: audio interrupted, but answered correctly.
    _answer(
        client,
        aid,
        1,
        {"selected": items[1]["answer_key"]["correct"], "audio_interrupted": True},
        "k1",
    )
    # FIB: audio interrupted and nothing answered.
    _answer(client, aid, 2, {"audio_interrupted": True}, "k2")
    client.post(f"/v1/exam-attempts/{aid}/finish", headers=STUDENT)
    rep = client.get(f"/v1/exam-attempts/{aid}/report", headers=STUDENT).json()
    rows = rep["items"]
    assert rows[0]["scoring_status"] == "form_only" and not rows[0]["audio_interrupted"]
    assert rows[1]["scoring_status"] == "scored" and rows[1]["audio_interrupted"]
    assert rows[1]["points"] == rows[1]["max_points"]
    assert rows[2]["answered"] is False and rows[2]["scoring_status"] == "unanswered"
    assert rows[2]["audio_interrupted"] is True
    assert rows[2]["max_points"] == len(items[2]["answer_key"]["blanks"])


def test_practice_items_require_auth(client):
    # Practice items include keys, so they are never served anonymously.
    assert client.get("/v1/practice/items").status_code in (401, 403)
    assert client.get("/v1/practice/items", headers=EDITOR).status_code == 200
