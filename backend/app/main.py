"""PTE Expert API: a modular monolith (see docs/02-architecture.md)."""

from __future__ import annotations

from fastapi import FastAPI

from .modules import content, exam, me


def create_app() -> FastAPI:
    app = FastAPI(title="PTE Expert API", version="0.1.0")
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
