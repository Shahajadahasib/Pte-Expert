"""Authentication (bearer JWT) and role-based access control.

Identity comes from an external provider (OIDC, provider not yet chosen; see
docs/07 open questions). Roles are stored in our database, never trusted from
the token (except the dev-only bootstrap described below).
"""

from __future__ import annotations

import uuid
from collections.abc import Callable
from dataclasses import dataclass
from datetime import UTC, datetime
from functools import lru_cache

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from .config import Settings, get_settings
from .db import get_db
from .models import AppUser, UserRole

_bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class Principal:
    user_id: uuid.UUID
    subject: str
    roles: frozenset[str]

    def has(self, *roles: str) -> bool:
        return bool(self.roles.intersection(roles)) or "admin" in self.roles


@lru_cache
def _jwks_client(url: str) -> jwt.PyJWKClient:
    return jwt.PyJWKClient(url, cache_keys=True)


class _DevTokenRejected(jwt.PyJWTError):
    pass


def _check_dev_token_policy(claims: dict, settings: Settings) -> None:
    """D-17a: bounded lifetime, not-before cut-off, per-token revocation.
    Errors carry no token material (the API returns a generic 401)."""
    now = datetime.now(UTC).timestamp()
    iat, exp = float(claims["iat"]), float(claims["exp"])
    if exp - iat > settings.dev_token_max_days * 86400:
        raise _DevTokenRejected("lifetime exceeds maximum")
    if iat > now + 60:
        raise _DevTokenRejected("issued in the future")
    nb = settings.dev_tokens_not_before
    if nb is not None:
        nb_ts = (nb if nb.tzinfo else nb.replace(tzinfo=UTC)).timestamp()
        if iat < nb_ts:
            raise _DevTokenRejected("issued before the revocation cut-off")
    revoked = {j.strip() for j in settings.dev_revoked_jtis.split(",") if j.strip()}
    if str(claims["jti"]) in revoked:
        raise _DevTokenRejected("revoked")


def decode_token(token: str, settings: Settings) -> dict:
    try:
        if settings.auth_mode == "dev":
            claims = jwt.decode(
                token,
                settings.dev_jwt_secret,
                algorithms=["HS256"],
                options={"require": ["sub", "exp", "iat", "jti"]},
            )
            _check_dev_token_policy(claims, settings)
            return claims
        key = _jwks_client(settings.oidc_jwks_url).get_signing_key_from_jwt(token)
        return jwt.decode(
            token,
            key.key,
            algorithms=["RS256", "ES256"],
            audience=settings.oidc_audience,
            issuer=settings.oidc_issuer,
            options={"require": ["sub", "exp", "iss", "aud"]},
        )
    except jwt.PyJWTError as e:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "invalid token") from e


def get_principal(
    creds: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: Session = Depends(get_db),
    settings: Settings = Depends(get_settings),
) -> Principal:
    if creds is None or creds.scheme.lower() != "bearer":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "missing bearer token")
    claims = decode_token(creds.credentials, settings)
    sub = str(claims["sub"])
    user = db.scalar(select(AppUser).where(AppUser.auth_subject == sub))
    if user is None:
        user = AppUser(auth_subject=sub)
        db.add(user)
        db.flush()
        db.add(UserRole(user_id=user.id, role="student"))
        # Dev-only bootstrap: lets local tooling create staff accounts.
        if settings.auth_mode == "dev" and settings.env != "production":
            for r in claims.get("bootstrap_roles", []):
                if r != "student":
                    db.add(UserRole(user_id=user.id, role=r))
        db.commit()
    if user.deleted_at is not None:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "account deleted")
    roles = frozenset(db.scalars(select(UserRole.role).where(UserRole.user_id == user.id)))
    return Principal(user_id=user.id, subject=sub, roles=roles)


def require_roles(*roles: str) -> Callable[..., Principal]:
    def dep(p: Principal = Depends(get_principal)) -> Principal:
        if not p.has(*roles):
            raise HTTPException(status.HTTP_403_FORBIDDEN, "insufficient role")
        return p

    return dep


def utcnow() -> datetime:
    """Clock dependency, overridden in tests."""
    return datetime.now(UTC)
