from __future__ import annotations

import uuid
from datetime import datetime
from typing import Any

from pydantic import BaseModel, Field


class ItemCreate(BaseModel):
    public_code: str = Field(min_length=3, max_length=40)
    task_type: str
    topic: str | None = None
    content: dict[str, Any]
    answer_key: dict[str, Any] = {}
    model_answer: str | None = None
    explanation: dict[str, Any] = {}
    licence: dict[str, Any] = Field(
        description="e.g. {'kind': 'original'} or {'kind': 'licensed', 'holder': ...}"
    )
    source: str = "human"
    difficulty_authored: float | None = None


class ItemVersionCreate(BaseModel):
    content: dict[str, Any]
    answer_key: dict[str, Any] = {}
    model_answer: str | None = None
    explanation: dict[str, Any] = {}
    licence: dict[str, Any]
    difficulty_authored: float | None = None


class ReviewCreate(BaseModel):
    stage: str
    decision: str
    notes: str | None = None


class AdminItemOut(BaseModel):
    id: uuid.UUID
    public_code: str
    task_type: str
    status: str
    current_version_id: uuid.UUID | None
    latest_version: int


class PracticeItemOut(BaseModel):
    """Teacher Mode: includes keys and explanations."""

    id: uuid.UUID
    version_id: uuid.UUID
    task_type: str
    topic: str | None
    content: dict[str, Any]
    answer_key: dict[str, Any]
    model_answer: str | None
    explanation: dict[str, Any]


class ExamItemOut(BaseModel):
    """Exam Mode: content only. Never add answer_key/model_answer/explanation."""

    seq: int
    task_type: str
    section: str
    content: dict[str, Any]


class ResponseIn(BaseModel):
    response: dict[str, Any]


class ExamResponseIn(BaseModel):
    seq: int
    response: dict[str, Any]


class ScoreOut(BaseModel):
    points: int
    max_points: int
    gated: bool
    details: dict[str, Any]
    rules_version: str


class TestFormCreate(BaseModel):
    name: str
    section_seconds: dict[str, int]
    item_ids: list[uuid.UUID]


class AttemptOut(BaseModel):
    id: uuid.UUID
    status: str
    total_items: int
    current: ExamItemOut | None
    remaining_seconds: int  # until the current item closes (item or section)
    section_remaining_seconds: int
    item_remaining_seconds: int | None  # null when the item has no own timer
    server_time: datetime
    # D-18: network-tolerance window after a deadline (0 = strict mode).
    submit_grace_seconds: int = 5


class ConsentIn(BaseModel):
    purpose: str
    version: str
    granted: bool


class MeOut(BaseModel):
    id: uuid.UUID
    roles: list[str]
    ui_locale: str
    explanation_locale: str
    pronunciation_variety: str


class MePatch(BaseModel):
    ui_locale: str | None = Field(default=None, max_length=16)
    explanation_locale: str | None = Field(default=None, max_length=16)
    pronunciation_variety: str | None = Field(default=None, pattern="^en-(US|GB|AU)$")
