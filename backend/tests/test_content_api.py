from conftest import EDITOR, MCSA, REVIEWER, RO, STUDENT, publish, token

from app.scoring.objective import OBJECTIVE_RULES_VERSION


def test_requires_auth(client):
    assert client.get("/v1/practice/items").status_code == 401
    bad = {"Authorization": "Bearer not-a-jwt"}
    assert client.get("/v1/practice/items", headers=bad).status_code == 401


def test_students_cannot_author(client):
    assert client.post("/v1/admin/items", json=MCSA, headers=STUDENT).status_code == 403


def test_invalid_answer_key_rejected(client):
    bad = {**MCSA, "answer_key": {"correct": "Z"}}
    r = client.post("/v1/admin/items", json=bad, headers=EDITOR)
    assert r.status_code == 422
    assert "one of the options" in r.text


def test_reorder_key_must_be_permutation(client):
    bad = {**RO, "answer_key": {"order": ["P1", "P2"]}}
    assert client.post("/v1/admin/items", json=bad, headers=EDITOR).status_code == 422


def test_licence_required(client):
    bad = {**MCSA, "licence": {}}
    assert client.post("/v1/admin/items", json=bad, headers=EDITOR).status_code == 422


def test_duplicate_content_detected(client):
    assert client.post("/v1/admin/items", json=MCSA, headers=EDITOR).status_code == 201
    dup = {**MCSA, "public_code": "rmcs-0002"}
    assert client.post("/v1/admin/items", json=dup, headers=EDITOR).status_code == 409


def test_unpublished_items_invisible_to_students(client):
    client.post("/v1/admin/items", json=MCSA, headers=EDITOR)
    assert client.get("/v1/practice/items", headers=STUDENT).json() == []


def test_publish_requires_final_approval(client):
    item_id = client.post("/v1/admin/items", json=MCSA, headers=EDITOR).json()["id"]
    assert client.post(f"/v1/admin/items/{item_id}/publish", headers=REVIEWER).status_code == 409


def test_author_cannot_self_review(client):
    both = token("editor-reviewer", "content_editor", "content_reviewer")
    item_id = client.post("/v1/admin/items", json=MCSA, headers=both).json()["id"]
    r = client.post(
        f"/v1/admin/items/{item_id}/versions/1/reviews",
        json={"stage": "final", "decision": "approve"},
        headers=both,
    )
    assert r.status_code == 403


def test_new_version_needs_new_approval_but_old_stays_live(client):
    item_id = publish(client, MCSA)
    v2 = {k: MCSA[k] for k in ("answer_key", "explanation", "licence")}
    v2["content"] = {**MCSA["content"], "question": "Updated question?"}
    r = client.post(f"/v1/admin/items/{item_id}/versions", json=v2, headers=EDITOR)
    assert r.json()["latest_version"] == 2
    items = client.get("/v1/practice/items", headers=STUDENT).json()
    assert items[0]["content"]["question"] == MCSA["content"]["question"]
    assert client.post(f"/v1/admin/items/{item_id}/publish", headers=REVIEWER).status_code == 409


def test_practice_scoring_and_append_only_audit(client):
    item_id = publish(client, MCSA)
    items = client.get("/v1/practice/items", headers=STUDENT).json()
    assert items[0]["answer_key"] == {"correct": "B"}  # Teacher Mode may see keys
    r = client.post(
        f"/v1/practice/items/{item_id}/responses",
        json={"response": {"selected": "B"}},
        headers=STUDENT,
    )
    assert r.status_code == 201
    assert r.json()["points"] == 1
    assert r.json()["rules_version"] == OBJECTIVE_RULES_VERSION


def test_practice_idempotent_retry(client):
    item_id = publish(client, MCSA)
    h = {**STUDENT, "Idempotency-Key": "k1"}
    a = client.post(
        f"/v1/practice/items/{item_id}/responses", json={"response": {"selected": "A"}}, headers=h
    )
    b = client.post(
        f"/v1/practice/items/{item_id}/responses", json={"response": {"selected": "A"}}, headers=h
    )
    assert a.status_code == b.status_code == 201
    assert a.json() == b.json()


def test_retired_items_disappear(client):
    item_id = publish(client, MCSA)
    client.post(f"/v1/admin/items/{item_id}/retire", headers=REVIEWER)
    assert client.get("/v1/practice/items", headers=STUDENT).json() == []


def test_idempotency_key_cannot_replay_a_different_request(client):
    """TD-05: reusing a key for another item or another answer is a conflict."""
    first = publish(client, MCSA)
    second = publish(client, {**RO})
    h = {**STUDENT, "Idempotency-Key": "k-shared"}
    ok = client.post(
        f"/v1/practice/items/{first}/responses", json={"response": {"selected": "B"}}, headers=h
    )
    assert ok.status_code == 201 and ok.json()["points"] == 1
    other_item = client.post(
        f"/v1/practice/items/{second}/responses",
        json={"response": {"order": ["P1", "P2", "P3"]}},
        headers=h,
    )
    assert other_item.status_code == 409
    other_answer = client.post(
        f"/v1/practice/items/{first}/responses", json={"response": {"selected": "A"}}, headers=h
    )
    assert other_answer.status_code == 409
    replay = client.post(
        f"/v1/practice/items/{first}/responses", json={"response": {"selected": "B"}}, headers=h
    )
    assert replay.status_code == 201 and replay.json()["points"] == 1


def test_practice_ai_required_task_returns_501(client):
    """TD-04: tasks that need AI scoring are refused, never given an invented score."""
    ra = {
        "public_code": "ra-0001",
        "task_type": "readAloud",
        "content": {"passage": "Read this short original sentence aloud."},
        "licence": {"kind": "original"},
    }
    item_id = publish(client, ra)
    r = client.post(
        f"/v1/practice/items/{item_id}/responses",
        json={"response": {"audio_asset_id": "x"}},
        headers=STUDENT,
    )
    assert r.status_code == 501
    assert "AI scoring" in r.json()["detail"]
