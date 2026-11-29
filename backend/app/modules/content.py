"""Question bank: admin authoring/review/publish and Teacher-Mode practice."""

from __future__ import annotations

import hashlib
import json
import uuid

from fastapi import APIRouter, Depends, Header, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..auth import Principal, get_principal, require_roles
from ..db import get_db
from ..models import (
    REVIEW_DECISIONS,
    REVIEW_STAGES,
    Item,
    ItemResponse,
    ItemScore,
    ItemVersion,
    Review,
)
from ..scoring.dispatch import InvalidResponse, NotScorableHere, score, validate_response
from .item_validation import validate_item
from .schemas import (
    AdminItemOut,
    ItemCreate,
    ItemVersionCreate,
    PracticeItemOut,
    ResponseIn,
    ReviewCreate,
    ScoreOut,
)

admin = APIRouter(prefix="/v1/admin/items", tags=["admin: items"])
practice = APIRouter(prefix="/v1/practice", tags=["practice"])

editor = require_roles("content_editor")
reviewer = require_roles("content_reviewer")


def content_hash(content: dict) -> str:
    return hashlib.sha256(json.dumps(content, sort_keys=True).encode()).hexdigest()


def _latest(db: Session, item_id: uuid.UUID) -> ItemVersion | None:
    return db.scalar(
        select(ItemVersion)
        .where(ItemVersion.item_id == item_id)
        .order_by(ItemVersion.version.desc())
        .limit(1)
    )


def _out(db: Session, item: Item) -> AdminItemOut:
    latest = _latest(db, item.id)
    return AdminItemOut(
        id=item.id,
        public_code=item.public_code,
        task_type=item.task_type,
        status=item.status,
        current_version_id=item.current_version_id,
        latest_version=latest.version if latest else 0,
    )


def _check(db: Session, task: str, body, exclude_item: uuid.UUID | None = None) -> str:
    errs = validate_item(task, body.content, body.answer_key)
    if not body.licence.get("kind"):
        errs.append("licence.kind is required (original / licensed / cc)")
    if errs:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_CONTENT, errs)
    h = content_hash(body.content)
    dup = db.scalar(
        select(ItemVersion.item_id).where(
            ItemVersion.content_hash == h,
            ItemVersion.item_id != exclude_item if exclude_item else True,
        )
    )
    if dup:
        raise HTTPException(status.HTTP_409_CONFLICT, f"identical content exists in item {dup}")
    return h


@admin.post("", status_code=201)
def create_item(
    body: ItemCreate, p: Principal = Depends(editor), db: Session = Depends(get_db)
) -> AdminItemOut:
    h = _check(db, body.task_type, body)
    item = Item(public_code=body.public_code, task_type=body.task_type, topic=body.topic)
    db.add(item)
    try:
        db.flush()
    except IntegrityError as e:
        raise HTTPException(status.HTTP_409_CONFLICT, "public_code already exists") from e
    db.add(
        ItemVersion(
            item_id=item.id,
            version=1,
            content=body.content,
            answer_key=body.answer_key,
            model_answer=body.model_answer,
            explanation=body.explanation,
            licence=body.licence,
            source=body.source,
            difficulty_authored=body.difficulty_authored,
            content_hash=h,
            created_by=p.user_id,
        )
    )
    db.commit()
    return _out(db, item)


@admin.post("/{item_id}/versions", status_code=201)
def add_version(
    item_id: uuid.UUID,
    body: ItemVersionCreate,
    p: Principal = Depends(editor),
    db: Session = Depends(get_db),
) -> AdminItemOut:
    item = db.get(Item, item_id) or _404()
    h = _check(db, item.task_type, body, exclude_item=item.id)
    latest = _latest(db, item.id)
    db.add(
        ItemVersion(
            item_id=item.id,
            version=(latest.version if latest else 0) + 1,
            content=body.content,
            answer_key=body.answer_key,
            model_answer=body.model_answer,
            explanation=body.explanation,
            licence=body.licence,
            difficulty_authored=body.difficulty_authored,
            content_hash=h,
            created_by=p.user_id,
        )
    )
    if item.status != "published":
        item.status = "in_review"
    db.commit()
    return _out(db, item)


@admin.get("/{item_id}")
def get_item(
    item_id: uuid.UUID, _: Principal = Depends(editor), db: Session = Depends(get_db)
) -> AdminItemOut:
    return _out(db, db.get(Item, item_id) or _404())


@admin.post("/{item_id}/versions/{version}/reviews", status_code=201)
def review(
    item_id: uuid.UUID,
    version: int,
    body: ReviewCreate,
    p: Principal = Depends(reviewer),
    db: Session = Depends(get_db),
) -> dict:
    if body.stage not in REVIEW_STAGES or body.decision not in REVIEW_DECISIONS:
        raise HTTPException(422, "invalid stage or decision")
    iv = (
        db.scalar(
            select(ItemVersion).where(
                ItemVersion.item_id == item_id, ItemVersion.version == version
            )
        )
        or _404()
    )
    if iv.created_by == p.user_id:
        raise HTTPException(403, "authors cannot review their own item version")
    db.add(Review(item_version_id=iv.id, reviewer_id=p.user_id, **body.model_dump()))
    item = db.get(Item, item_id)
    if body.stage == "final" and body.decision == "approve" and item.status != "published":
        item.status = "approved"
    db.commit()
    return {"ok": True}


@admin.post("/{item_id}/publish")
def publish(
    item_id: uuid.UUID, _: Principal = Depends(reviewer), db: Session = Depends(get_db)
) -> AdminItemOut:
    item = db.get(Item, item_id) or _404()
    latest = _latest(db, item_id)
    approved = db.scalar(
        select(func.count())
        .select_from(Review)
        .where(
            Review.item_version_id == latest.id,
            Review.stage == "final",
            Review.decision == "approve",
        )
    )
    if not approved:
        raise HTTPException(409, "latest version has no final approval")
    item.current_version_id = latest.id
    item.status = "published"
    db.commit()
    return _out(db, item)


@admin.post("/{item_id}/retire")
def retire(
    item_id: uuid.UUID, _: Principal = Depends(reviewer), db: Session = Depends(get_db)
) -> AdminItemOut:
    item = db.get(Item, item_id) or _404()
    item.status = "retired"
    db.commit()
    return _out(db, item)


def _404():
    raise HTTPException(status.HTTP_404_NOT_FOUND, "not found")


def _practice_out(item: Item, iv: ItemVersion) -> PracticeItemOut:
    return PracticeItemOut(
        id=item.id,
        version_id=iv.id,
        task_type=item.task_type,
        topic=item.topic,
        content=iv.content,
        answer_key=iv.answer_key,
        model_answer=iv.model_answer,
        explanation=iv.explanation,
    )


@practice.get("/items")
def list_practice(
    task_type: str | None = None,
    _: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
) -> list[PracticeItemOut]:
    q = (
        select(Item, ItemVersion)
        .join(ItemVersion, ItemVersion.id == Item.current_version_id)
        .where(Item.status == "published")
        .order_by(Item.public_code)
    )
    if task_type:
        q = q.where(Item.task_type == task_type)
    return [_practice_out(i, v) for i, v in db.execute(q).all()]


@practice.post("/items/{item_id}/responses", status_code=201)
def practice_response(
    item_id: uuid.UUID,
    body: ResponseIn,
    idempotency_key: str | None = Header(default=None, max_length=80),
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
) -> ScoreOut:
    item = db.get(Item, item_id)
    if item is None or item.status != "published":
        _404()
    iv = db.get(ItemVersion, item.current_version_id)
    try:
        validate_response(item.task_type, body.response)
    except InvalidResponse as e:
        raise HTTPException(422, str(e)) from e
    try:
        result = score(item.task_type, iv.answer_key, body.response)
    except NotScorableHere as e:
        raise HTTPException(501, "this task type needs the AI scoring pipeline") from e
    except (KeyError, TypeError, ValueError) as e:
        raise HTTPException(422, "response does not match the item") from e
    resp = ItemResponse(
        user_id=p.user_id,
        item_version_id=iv.id,
        mode="practice",
        response=body.response,
        idempotency_key=idempotency_key,
    )
    db.add(resp)
    try:
        db.flush()
    except IntegrityError as dup:
        db.rollback()
        prior = db.scalar(
            select(ItemResponse).where(
                ItemResponse.user_id == p.user_id,
                ItemResponse.idempotency_key == idempotency_key,
            )
        )
        # A key may only replay the *same* request (TD-05). Reusing it for a
        # different item or a different answer is a client bug, not a retry.
        if prior is None or prior.item_version_id != iv.id or prior.response != body.response:
            raise HTTPException(
                status.HTTP_409_CONFLICT,
                "Idempotency-Key was already used for a different request",
            ) from dup
        score_row = db.scalar(
            select(ItemScore)
            .where(ItemScore.response_id == prior.id)
            .order_by(ItemScore.created_at.desc())
            .limit(1)
        )
        return ScoreOut.model_validate(score_row, from_attributes=True)
    db.add(ItemScore(response_id=resp.id, **result))
    db.commit()
    return ScoreOut(**result)
