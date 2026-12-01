"""Review 2, D-17/D-17a: dev-token lifetime cap, not-before cut-off, revocation,
and no credential material in error responses."""

import os
from datetime import UTC, datetime, timedelta

import jwt
import pytest

from app.config import Settings, get_settings

SECRET = os.environ["PTE_DEV_JWT_SECRET"]


def _tok(**over) -> str:
    now = datetime.now(UTC)
    claims = {"sub": "owner", "iat": now, "exp": now + timedelta(days=1), "jti": "j-1"}
    claims.update(over)
    claims = {k: v for k, v in claims.items() if v is not None}
    return jwt.encode(claims, SECRET, algorithm="HS256")


def _get(client, t):
    return client.get("/v1/me", headers={"Authorization": f"Bearer {t}"})


def _settings(client, **over):
    s = Settings(**over)
    client.app.dependency_overrides[get_settings] = lambda: s


def test_valid_short_lived_token_is_accepted(client):
    assert _get(client, _tok()).status_code == 200


@pytest.mark.parametrize("missing", ["iat", "jti", "exp", "sub"])
def test_required_claims(client, missing):
    assert _get(client, _tok(**{missing: None})).status_code == 401


def test_lifetime_above_maximum_is_rejected_even_if_not_expired(client):
    now = datetime.now(UTC)
    assert _get(client, _tok(iat=now, exp=now + timedelta(days=31))).status_code == 401
    assert _get(client, _tok(iat=now, exp=now + timedelta(days=29))).status_code == 200


def test_lifetime_cap_is_configurable(client):
    _settings(client, dev_token_max_days=1)
    now = datetime.now(UTC)
    assert _get(client, _tok(iat=now, exp=now + timedelta(days=2))).status_code == 401
    assert _get(client, _tok(iat=now, exp=now + timedelta(hours=12))).status_code == 200


def test_iat_in_the_future_is_rejected(client):
    now = datetime.now(UTC)
    t = _tok(iat=now + timedelta(hours=1), exp=now + timedelta(days=1))
    assert _get(client, t).status_code == 401


def test_expired_token_is_rejected(client):
    now = datetime.now(UTC)
    t = _tok(iat=now - timedelta(days=2), exp=now - timedelta(days=1))
    assert _get(client, t).status_code == 401


def test_not_before_cutoff_invalidates_all_older_tokens(client):
    old = _tok(iat=datetime.now(UTC) - timedelta(hours=2))
    assert _get(client, old).status_code == 200
    _settings(client, dev_tokens_not_before=datetime.now(UTC) - timedelta(hours=1))
    assert _get(client, old).status_code == 401
    assert _get(client, _tok()).status_code == 200  # newly minted still works


def test_revoked_jti_is_rejected(client):
    _settings(client, dev_revoked_jtis="other, j-1")
    assert _get(client, _tok(jti="j-1")).status_code == 401
    assert _get(client, _tok(jti="j-2")).status_code == 200


def test_wrong_signature_is_rejected(client):
    now = datetime.now(UTC)
    bad = jwt.encode(
        {"sub": "x", "iat": now, "exp": now + timedelta(hours=1), "jti": "a"},
        "another-secret-of-sufficient-length-000000",
        algorithm="HS256",
    )
    assert _get(client, bad).status_code == 401


def test_rejection_does_not_echo_token_or_reason(client):
    t = _tok(jti="secret-jti-value")
    _settings(client, dev_revoked_jtis="secret-jti-value")
    r = _get(client, t)
    assert r.status_code == 401
    assert t not in r.text and "secret-jti-value" not in r.text
    assert r.json() == {"detail": "invalid token"}


def test_settings_validate_grace_and_lifetime_bounds():
    with pytest.raises(ValueError):
        Settings(exam_submit_grace_seconds=6)
    with pytest.raises(ValueError):
        Settings(dev_token_max_days=31)
    assert Settings(exam_submit_grace_seconds=0).exam_submit_grace_seconds == 0
