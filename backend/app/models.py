"""Phase 1 subset of the schema in docs/05-database-design.md."""

from __future__ import annotations

import uuid
from datetime import datetime

from sqlalchemy import (
    JSON,
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    func,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

Json = JSON().with_variant(JSONB(), "postgresql")


def _uuid() -> uuid.UUID:
    return uuid.uuid4()


class Base(DeclarativeBase):
    pass


def _ts() -> Mapped[datetime]:
    return mapped_column(DateTime(timezone=True), server_default=func.now(), nullable=False)


ROLES = ("student", "teacher", "content_editor", "content_reviewer", "admin", "data_scientist")
CONSENT_PURPOSES = (
    "terms",
    "audio_processing",
    "research_use",
    "official_score_collection",
    "marketing",
)
ITEM_STATUSES = ("draft", "in_review", "approved", "published", "retired")
REVIEW_STAGES = ("quality", "answer_key", "difficulty", "language", "final")
REVIEW_DECISIONS = ("approve", "reject", "changes")
ATTEMPT_STATUSES = ("in_progress", "submitted", "scored")


def _in(col: str, values: tuple[str, ...]) -> str:
    return f"{col} IN ({', '.join(repr(v) for v in values)})"


class AppUser(Base):
    __tablename__ = "app_user"
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    auth_subject: Mapped[str] = mapped_column(String(255), unique=True)
    display_name: Mapped[str | None] = mapped_column(String(120))
    ui_locale: Mapped[str] = mapped_column(String(16), default="en")
    explanation_locale: Mapped[str] = mapped_column(String(16), default="en")
    pronunciation_variety: Mapped[str] = mapped_column(String(8), default="en-US")
    created_at: Mapped[datetime] = _ts()
    deleted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class UserRole(Base):
    __tablename__ = "user_role"
    __table_args__ = (CheckConstraint(_in("role", ROLES), name="ck_user_role_role"),)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("app_user.id", ondelete="CASCADE"), primary_key=True
    )
    role: Mapped[str] = mapped_column(String(32), primary_key=True)


class ConsentRecord(Base):
    """Append-only consent ledger. The latest row per (user, purpose) wins."""

    __tablename__ = "consent_record"
    __table_args__ = (CheckConstraint(_in("purpose", CONSENT_PURPOSES), name="ck_consent_purpose"),)
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = mapped_column(
        ForeignKey("app_user.id", ondelete="CASCADE"), index=True
    )
    purpose: Mapped[str] = mapped_column(String(40))
    version: Mapped[str] = mapped_column(String(40))
    granted: Mapped[bool] = mapped_column(Boolean)
    created_at: Mapped[datetime] = _ts()


class Item(Base):
    __tablename__ = "item"
    __table_args__ = (CheckConstraint(_in("status", ITEM_STATUSES), name="ck_item_status"),)
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    public_code: Mapped[str] = mapped_column(String(40), unique=True)
    task_type: Mapped[str] = mapped_column(String(48), index=True)
    topic: Mapped[str | None] = mapped_column(String(120))
    status: Mapped[str] = mapped_column(String(16), default="draft")
    current_version_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("item_version.id", use_alter=True, name="fk_item_current_version")
    )
    exposure_count: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = _ts()


class ItemVersion(Base):
    """Immutable once created. Edits create a new version."""

    __tablename__ = "item_version"
    __table_args__ = (UniqueConstraint("item_id", "version", name="uq_item_version"),)
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    item_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("item.id"), index=True)
    version: Mapped[int] = mapped_column(Integer)
    content: Mapped[dict] = mapped_column(Json)
    answer_key: Mapped[dict] = mapped_column(Json, default=dict)
    model_answer: Mapped[str | None] = mapped_column(Text)
    explanation: Mapped[dict] = mapped_column(Json, default=dict)
    rubric_version: Mapped[str | None] = mapped_column(String(40))
    source: Mapped[str] = mapped_column(String(16), default="human")
    licence: Mapped[dict] = mapped_column(Json, default=dict)
    difficulty_authored: Mapped[float | None]
    content_hash: Mapped[str] = mapped_column(String(64), index=True)
    created_by: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("app_user.id"))
    created_at: Mapped[datetime] = _ts()


class Review(Base):
    __tablename__ = "review"
    __table_args__ = (
        CheckConstraint(_in("stage", REVIEW_STAGES), name="ck_review_stage"),
        CheckConstraint(_in("decision", REVIEW_DECISIONS), name="ck_review_decision"),
    )
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    item_version_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("item_version.id"), index=True)
    reviewer_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("app_user.id"))
    stage: Mapped[str] = mapped_column(String(16))
    decision: Mapped[str] = mapped_column(String(16))
    notes: Mapped[str | None] = mapped_column(Text)
    created_at: Mapped[datetime] = _ts()


class TestForm(Base):
    __tablename__ = "test_form"
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    name: Mapped[str] = mapped_column(String(120))
    kind: Mapped[str] = mapped_column(String(16), default="custom")
    section_seconds: Mapped[dict] = mapped_column(Json)
    created_at: Mapped[datetime] = _ts()


class TestFormItem(Base):
    __tablename__ = "test_form_item"
    test_form_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("test_form.id"), primary_key=True)
    seq: Mapped[int] = mapped_column(Integer, primary_key=True)
    section: Mapped[str] = mapped_column(String(20))
    item_version_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("item_version.id"))
    # Per-question timer in seconds (SWT/WE/SST), null when section-timed only.
    item_seconds: Mapped[int | None] = mapped_column(Integer)


class ExamAttempt(Base):
    __tablename__ = "exam_attempt"
    __table_args__ = (CheckConstraint(_in("status", ATTEMPT_STATUSES), name="ck_attempt_status"),)
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("app_user.id"), index=True)
    test_form_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("test_form.id"))
    status: Mapped[str] = mapped_column(String(16), default="in_progress")
    current_seq: Mapped[int] = mapped_column(Integer, default=0)
    section_deadlines: Mapped[dict] = mapped_column(Json, default=dict)
    item_deadlines: Mapped[dict] = mapped_column(Json, default=dict)
    # D-18: snapshot of the server's submit grace when the attempt started,
    # so a configuration change never alters a running attempt.
    submit_grace_seconds: Mapped[int] = mapped_column(Integer, default=5, server_default="5")
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    submitted_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class ItemResponse(Base):
    __tablename__ = "item_response"
    __table_args__ = (
        UniqueConstraint("attempt_id", "seq", name="uq_response_attempt_seq"),
        UniqueConstraint("user_id", "idempotency_key", name="uq_response_idempotency"),
    )
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    attempt_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("exam_attempt.id"), index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("app_user.id"), index=True)
    item_version_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("item_version.id"))
    seq: Mapped[int | None] = mapped_column(Integer)
    mode: Mapped[str] = mapped_column(String(10))  # exam | practice
    response: Mapped[dict] = mapped_column(Json)
    idempotency_key: Mapped[str | None] = mapped_column(String(80))
    created_at: Mapped[datetime] = _ts()


class ItemScore(Base):
    """Append-only (enforced by a DB trigger, see migration 0001). At most one
    score per response per rules version (migration 0003, Review 1 R3):
    re-scoring with a new rules/model version appends a new row."""

    __tablename__ = "item_score"
    __table_args__ = (
        UniqueConstraint("response_id", "rules_version", name="uq_item_score_response_version"),
    )
    id: Mapped[uuid.UUID] = mapped_column(primary_key=True, default=_uuid)
    response_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("item_response.id"), index=True)
    points: Mapped[int] = mapped_column(Integer)
    max_points: Mapped[int] = mapped_column(Integer)
    gated: Mapped[bool] = mapped_column(Boolean, default=False)
    details: Mapped[dict] = mapped_column(Json, default=dict)
    rules_version: Mapped[str] = mapped_column(String(40))
    created_at: Mapped[datetime] = _ts()
