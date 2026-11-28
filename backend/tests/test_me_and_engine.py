from datetime import UTC, datetime, timedelta

import pytest
from conftest import STUDENT

from app.modules.exam_engine import EngineState, ExamRuleViolation

T0 = datetime(2026, 1, 1, 9, tzinfo=UTC)


def eng():
    e = EngineState(
        sections=["speakingWriting", "reading", "reading", "listening"],
        section_seconds={"speakingWriting": 600, "reading": 1800, "listening": 1800},
    )
    e.start(T0)
    return e


def test_engine_matches_dart_semantics():
    e = eng()
    e.accept(0, T0 + timedelta(minutes=4))
    assert e.deadlines["reading"] == T0 + timedelta(minutes=34)
    e.enforce_deadlines(T0 + timedelta(minutes=40))
    assert e.current_seq == 3
    assert e.deadlines["listening"] == T0 + timedelta(minutes=64)
    with pytest.raises(ExamRuleViolation):
        e.accept(2, T0 + timedelta(minutes=41))
    e.enforce_deadlines(T0 + timedelta(hours=3))
    assert e.submitted and e.remaining(T0) == timedelta(0)


def test_me_defaults_and_independent_locales(client):
    me = client.get("/v1/me", headers=STUDENT).json()
    assert me["roles"] == ["student"]
    r = client.patch("/v1/me", json={"ui_locale": "hi"}, headers=STUDENT).json()
    assert (r["ui_locale"], r["explanation_locale"]) == ("hi", "en")
    bad = client.patch("/v1/me", json={"pronunciation_variety": "fr-FR"}, headers=STUDENT)
    assert bad.status_code == 422


def test_dev_bootstrap_roles_cannot_be_reclaimed_later(client):
    # Roles come from the DB after first login. A later token can't add roles.
    client.get("/v1/me", headers=STUDENT)
    from conftest import token

    again = token("student-1", "admin")
    assert client.get("/v1/me", headers=again).json()["roles"] == ["student"]


def test_consent_ledger_latest_wins(client):
    client.post(
        "/v1/me/consents",
        json={"purpose": "research_use", "version": "v1", "granted": True},
        headers=STUDENT,
    )
    r = client.post(
        "/v1/me/consents",
        json={"purpose": "research_use", "version": "v1", "granted": False},
        headers=STUDENT,
    )
    assert r.json() == {"research_use": {"granted": False, "version": "v1"}}
    bad = client.post(
        "/v1/me/consents",
        json={"purpose": "sell_data", "version": "v1", "granted": True},
        headers=STUDENT,
    )
    assert bad.status_code == 422
