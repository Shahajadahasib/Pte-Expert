"""Settings come only from environment variables (or a .env file in development)."""

from __future__ import annotations

from functools import lru_cache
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

    @model_validator(mode="after")
    def _check(self) -> Settings:
        if self.env == "production" and self.auth_mode == "dev":
            raise ValueError("auth_mode=dev is not allowed in production")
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
