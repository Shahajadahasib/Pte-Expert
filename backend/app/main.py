"""PTE Expert API: a modular monolith (see docs/02-architecture.md)."""

from __future__ import annotations

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import get_settings
from .modules import content, exam, me


def create_app() -> FastAPI:
    app = FastAPI(title="PTE Expert API", version="0.1.0")
    origins = [o.strip() for o in get_settings().cors_origins.split(",") if o.strip()]
    if origins:
        app.add_middleware(
            CORSMiddleware,
            allow_origins=origins,  # explicit list only, never "*"
            allow_methods=["GET", "POST", "PATCH", "DELETE"],
            allow_headers=["Authorization", "Content-Type", "Idempotency-Key"],
        )
    app.include_router(me.router)
    app.include_router(content.admin)
    app.include_router(content.practice)
    app.include_router(exam.forms)
    app.include_router(exam.attempts)

    @app.get("/v1/health", tags=["ops"])
    def health() -> dict:
        return {"status": "ok"}

    return app


app = create_app()
