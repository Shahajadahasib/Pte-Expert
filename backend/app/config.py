"""Settings come only from environment variables (or a .env file in development)."""

from __future__ import annotations

from functools import lru_cache
from datetime import datetime
from typing import Literal

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="PTE_", env_file=".env", extra="ignore")

    env: Literal["development", "test", "production"] = "development"
    database_url: str = "postgresql+psycopg://pte:pte@localhost:5432/pte_dev"

    # "oidc": verify RS256 tokens from a managed identity provider via JWKS.
    # "dev": HS256 tokens signed with dev_jwt_secret (never allowed in production).
    auth_mode: Literal["oidc", "dev"] = "dev"
    dev_jwt_secret: str | None = None
    oidc_issuer: str | None = None
    oidc_audience: str | None = None
    oidc_jwks_url: str | None = None

    # Browser origins allowed to call the API (Flutter web, admin). Comma-separated.
    cors_origins: str = ""

    # Dev-token policy (D-17a, Review 2). Dev tokens must carry iat/exp/jti;
    # lifetime (exp - iat) is capped; all tokens issued before
    # dev_tokens_not_before are invalid (rotate by setting it to "now");
    # individual tokens can be revoked by jti.
    dev_token_max_days: float = 30.0
    dev_tokens_not_before: datetime | None = None
    dev_revoked_jtis: str = ""

    # Exam submit grace in seconds (D-18): network tolerance only, not a
    # Pearson rule. 0 = strict mode. Must match the client's configuration.
    exam_submit_grace_seconds: int = 5

    @model_validator(mode="after")
    def _check(self) -> Settings:
        if self.env == "production" and self.auth_mode == "dev":
            raise ValueError("auth_mode=dev is not allowed in production")
        if not 0 <= self.exam_submit_grace_seconds <= 5:
            raise ValueError("PTE_EXAM_SUBMIT_GRACE_SECONDS must be between 0 and 5")
        if not 0 < self.dev_token_max_days <= 30:
            raise ValueError("PTE_DEV_TOKEN_MAX_DAYS must be in (0, 30]")
        if self.auth_mode == "dev" and len(self.dev_jwt_secret or "") < 32:
            raise ValueError("PTE_DEV_JWT_SECRET (>= 32 chars) is required when auth_mode=dev")
        if self.auth_mode == "oidc" and not (
            self.oidc_issuer and self.oidc_audience and self.oidc_jwks_url
        ):
            raise ValueError("OIDC issuer, audience and JWKS URL are required")
        return self


@lru_cache
def get_settings() -> Settings:
    return Settings()
