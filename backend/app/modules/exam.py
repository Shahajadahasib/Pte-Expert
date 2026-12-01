"""Examination Mode API. The server is the authority for order and time."""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta

from fastapi import APIRouter, Depends, Header, HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..auth import Principal, get_principal, require_roles, utcnow
from ..config import Settings, get_settings
from ..db import get_db
from ..models import ExamAttempt, Item, ItemResponse, ItemScore, ItemVersion, TestForm, TestFormItem
from ..scoring.dispatch import (
    InvalidResponse,
    NotScorableHere,
    max_points,
    score,
    validate_response,
)
from ..scoring.objective import OBJECTIVE_RULES_VERSION
from ..spec import ITEM_SECONDS, SECTION_ORDER, TASK_ORDER, TASK_SECTION
from .exam_engine import EngineState, ExamRuleViolation
from .schemas import AttemptOut, ExamItemOut, ExamResponseIn, TestFormCreate

# Response metadata key set by the client when prompt audio was interrupted.
AUDIO_INTERRUPTED = "audio_interrupted"


def has_answer(resp: dict) -> bool:
    """True if the response holds an answer, not only metadata."""
    return any(k != AUDIO_INTERRUPTED for k in resp)


forms = APIRouter(prefix="/v1/admin/test-forms", tags=["admin: test forms"])
attempts = APIRouter(prefix="/v1/exam-attempts", tags=["exam"])
reviewer = require_roles("content_reviewer")


@forms.post("", status_code=201)
def create_form(
    body: TestFormCreate,
    _: Principal = Depends(reviewer),
    db: Session = Depends(get_db),
) -> dict:
    rows: list[tuple[Item, ItemVersion]] = []
    for iid in body.item_ids:
        item = db.get(Item, iid)
        if item is None or item.status != "published":
            raise HTTPException(422, f"item {iid} is not published")
        rows.append((item, db.get(ItemVersion, item.current_version_id)))
    order = [TASK_ORDER[i.task_type] for i, _ in rows]
    if order != sorted(order):
        raise HTTPException(422, "items must follow the official task order")
    sections = {TASK_SECTION[i.task_type] for i, _ in rows}
    missing = [s for s in sections if body.section_seconds.get(s, 0) <= 0]
    if missing or not rows:
        raise HTTPException(422, f"positive section_seconds required for {missing}")
    form = TestForm(
        name=body.name,
        section_seconds={s: body.section_seconds[s] for s in SECTION_ORDER if s in sections},
    )
    db.add(form)
    db.flush()
    for seq, (item, iv) in enumerate(rows):
        db.add(
            TestFormItem(
                test_form_id=form.id,
                seq=seq,
                section=TASK_SECTION[item.task_type],
                item_version_id=iv.id,
                item_seconds=ITEM_SECONDS.get(item.task_type),
            )
        )
    db.commit()
    return {"id": str(form.id), "items": len(rows)}


def _slots(db: Session, form_id: uuid.UUID) -> list[TestFormItem]:
    return list(
        db.scalars(
            select(TestFormItem)
            .where(TestFormItem.test_form_id == form_id)
            .order_by(TestFormItem.seq)
        )
    )


def _engine(a: ExamAttempt, slots: list[TestFormItem], form: TestForm) -> EngineState:
    return EngineState(
        sections=[s.section for s in slots],
        section_seconds=form.section_seconds,
        item_seconds=[s.item_seconds for s in slots],
        current_seq=a.current_seq,
        deadlines={k: datetime.fromisoformat(v) for k, v in a.section_deadlines.items()},
        item_deadlines={
            int(k): datetime.fromisoformat(v) for k, v in (a.item_deadlines or {}).items()
        },
        submitted=a.status != "in_progress",
        grace=timedelta(seconds=a.submit_grace_seconds),
    )


def _save(db: Session, a: ExamAttempt, e: EngineState, now: datetime) -> None:
    """Persists engine state. When the attempt has just become submitted, it is
    finalised (scored) in the same transaction, so reading a report never
    triggers scoring (TD-07)."""
    a.current_seq = e.current_seq
    a.section_deadlines = {k: v.isoformat() for k, v in e.deadlines.items()}
    a.item_deadlines = {str(k): v.isoformat() for k, v in e.item_deadlines.items()}
    if e.submitted and a.status == "in_progress":
        a.status = "submitted"
        a.submitted_at = now
        _finalize(db, a)


def _load(db: Session, attempt_id: uuid.UUID, p: Principal, *, lock: bool = True):
    # Mutating requests take a row lock (SELECT ... FOR UPDATE) for the rest
    # of the transaction, so concurrent writes on one attempt are serialised
    # (Review 1, R3). Read-only GETs (D-19, Review 2) take no lock and never
    # write.
    a = db.get(ExamAttempt, attempt_id, with_for_update=lock)
    # Same 404 for missing and foreign attempts (no existence leak).
    if a is None or a.user_id != p.user_id:
        raise HTTPException(404, "not found")
    form = db.get(TestForm, a.test_form_id)
    slots = _slots(db, form.id)
    return a, form, slots


def _view(db: Session, a: ExamAttempt, slots, e: EngineState, now: datetime) -> AttemptOut:
    current = None
    if not e.submitted:
        slot = slots[e.current_seq]
        iv = db.get(ItemVersion, slot.item_version_id)
        item = db.get(Item, iv.item_id)
        current = ExamItemOut(
            seq=slot.seq, task_type=item.task_type, section=slot.section, content=iv.content
        )
    # D-19: a GET never persists anything. If the deadlines have passed but no
    # write has finalised the attempt yet, it is reported as "ended"; the
    # client then calls POST /finalize.
    status = "ended" if e.submitted and a.status == "in_progress" else a.status
    return AttemptOut(
        id=a.id,
        status=status,
        total_items=len(slots),
        current=current,
        remaining_seconds=int(e.remaining(now).total_seconds()),
        section_remaining_seconds=int(e.section_remaining(now).total_seconds()),
        item_remaining_seconds=(
            None if (ir := e.item_remaining(now)) is None else int(ir.total_seconds())
        ),
        server_time=now,
        submit_grace_seconds=a.submit_grace_seconds,
    )


@attempts.get("/forms")
def available_forms(
    _: Principal = Depends(get_principal), db: Session = Depends(get_db)
) -> list[dict]:
    """Mock tests a student can start."""
    out = []
    for f in db.scalars(select(TestForm).order_by(TestForm.created_at)):
        out.append(
            {
                "id": str(f.id),
                "name": f.name,
                "total_items": len(_slots(db, f.id)),
                "section_seconds": f.section_seconds,
                # Pearson publishes only approximate section ranges, so section
                # limits are always our choice; question timers follow Pearson.
                "section_timing": "custom",
                "item_timers": "pearson",
            }
        )
    return out


@attempts.get("/active")
def active_attempt(
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
) -> AttemptOut | None:
    """The student's newest unfinalised attempt, if any (used to resume).
    Read-only: an attempt whose time is up is returned as "ended"."""
    a = db.scalar(
        select(ExamAttempt)
        .where(ExamAttempt.user_id == p.user_id, ExamAttempt.status == "in_progress")
        .order_by(ExamAttempt.started_at.desc())
        .limit(1)
    )
    if a is None:
        return None
    return resume(a.id, p, db, now)


@attempts.post("", status_code=201)
def start(
    test_form_id: uuid.UUID,
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
    settings: Settings = Depends(get_settings),
) -> AttemptOut:
    form = db.get(TestForm, test_form_id)
    if form is None:
        raise HTTPException(404, "not found")
    slots = _slots(db, form.id)
    grace = settings.exam_submit_grace_seconds
    a = ExamAttempt(
        user_id=p.user_id, test_form_id=form.id, started_at=now, submit_grace_seconds=grace
    )
    e = EngineState(
        sections=[s.section for s in slots],
        section_seconds=form.section_seconds,
        item_seconds=[s.item_seconds for s in slots],
        grace=timedelta(seconds=grace),
    )
    e.start(now)
    _save(db, a, e, now)
    db.add(a)
    db.commit()
    return _view(db, a, slots, e, now)


@attempts.get("/{attempt_id}")
def resume(
    attempt_id: uuid.UUID,
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
) -> AttemptOut:
    """Current state. Read-only (D-19): deadlines are applied in memory only."""
    a, form, slots = _load(db, attempt_id, p, lock=False)
    e = _engine(a, slots, form)
    e.enforce_deadlines(now)
    return _view(db, a, slots, e, now)


@attempts.post("/{attempt_id}/finalize")
def finalize(
    attempt_id: uuid.UUID,
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
) -> AttemptOut:
    """Explicit finalisation of an attempt whose time is up (D-19, Review 2).

    Idempotent: an already-finalised attempt is returned unchanged; scoring
    runs once (row lock + status guard + unique score constraint). It never
    ends a running attempt early: that is POST /finish."""
    a, form, slots = _load(db, attempt_id, p)
    e = _engine(a, slots, form)
    e.enforce_deadlines(now)
    if not e.submitted:
        raise HTTPException(409, "attempt still in progress")
    _save(db, a, e, now)
    db.commit()
    return _view(db, a, slots, e, now)


@attempts.post("/{attempt_id}/responses")
def answer(
    attempt_id: uuid.UUID,
    body: ExamResponseIn,
    idempotency_key: str = Header(max_length=80),
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
) -> AttemptOut:
    a, form, slots = _load(db, attempt_id, p)
    prior = db.scalar(
        select(ItemResponse).where(
            ItemResponse.user_id == p.user_id, ItemResponse.idempotency_key == idempotency_key
        )
    )
    e = _engine(a, slots, form)
    if prior is not None:
        # Only an identical replay (same attempt, question and answer) is a
        # network retry; anything else reusing the key is rejected (TD-06).
        if prior.attempt_id != a.id or prior.seq != body.seq or prior.response != body.response:
            raise HTTPException(409, "Idempotency-Key was already used for a different answer")
        # A retry must not return stale state: apply deadlines first (R6).
        if e.enforce_deadlines(now):
            _save(db, a, e, now)
            db.commit()
        return _view(db, a, slots, e, now)
    if 0 <= body.seq < len(slots):
        task = db.get(Item, db.get(ItemVersion, slots[body.seq].item_version_id).item_id)
        try:
            validate_response(task.task_type, body.response)
        except InvalidResponse as ex:
            raise HTTPException(422, str(ex)) from ex
    try:
        e.accept(body.seq, now)
    except ExamRuleViolation as ex:
        _save(db, a, e, now)
        db.commit()
        raise HTTPException(409, str(ex)) from ex
    db.add(
        ItemResponse(
            attempt_id=a.id,
            user_id=p.user_id,
            item_version_id=slots[body.seq].item_version_id,
            seq=body.seq,
            mode="exam",
            response=body.response,
            idempotency_key=idempotency_key,
        )
    )
    _save(db, a, e, now)
    try:
        db.commit()
    except IntegrityError as ex:
        db.rollback()
        raise HTTPException(409, "response already recorded") from ex
    return _view(db, a, slots, e, now)


@attempts.post("/{attempt_id}/finish")
def finish(
    attempt_id: uuid.UUID,
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
) -> AttemptOut:
    a, form, slots = _load(db, attempt_id, p)
    e = _engine(a, slots, form)
    e.enforce_deadlines(now)
    e.submitted = True
    _save(db, a, e, now)
    db.commit()
    return _view(db, a, slots, e, now)


@attempts.get("/{attempt_id}/report")
def report(
    attempt_id: uuid.UUID,
    p: Principal = Depends(get_principal),
    db: Session = Depends(get_db),
    now: datetime = Depends(utcnow),
) -> dict:
    """Read-only (D-19): never scores or persists. Available once the
    attempt is finalised (by the last answer, POST /finish or POST /finalize)."""
    a, form, slots = _load(db, attempt_id, p, lock=False)
    if a.status != "scored":
        e = _engine(a, slots, form)
        e.enforce_deadlines(now)
        if e.submitted:
            raise HTTPException(409, "attempt has ended but is not finalised: POST /finalize")
        raise HTTPException(409, "attempt still in progress")
    rows = []
    for slot in slots:
        iv = db.get(ItemVersion, slot.item_version_id)
        item = db.get(Item, iv.item_id)
        resp = db.scalar(
            select(ItemResponse).where(
                ItemResponse.attempt_id == a.id, ItemResponse.seq == slot.seq
            )
        )
        sc = (
            db.scalar(
                select(ItemScore)
                .where(ItemScore.response_id == resp.id)
                .order_by(ItemScore.created_at.desc())
                .limit(1)
            )
            if resp
            else None
        )
        answered = resp is not None and has_answer(resp.response)
        status = (
            "unanswered"
            if not answered
            else "needs_ai_scoring"
            if sc is None
            else "invalid"
            if sc.details.get("invalid")
            else "form_only"
            if sc.details.get("incomplete")
            else "scored"
        )
        if not answered and max_points(item.task_type, iv.answer_key) is None:
            status = "unanswered"
        rows.append(
            {
                "seq": slot.seq,
                "task_type": item.task_type,
                "answered": answered,
                # D-07: prompt audio was interrupted; flagged, never replayed.
                "audio_interrupted": bool(
                    resp is not None and resp.response.get(AUDIO_INTERRUPTED) is True
                ),
                # unanswered | scored | invalid | form_only | needs_ai_scoring
                "scoring_status": status,
                "points": sc.points if sc else 0,
                # Unanswered objective items keep their maximum (R5).
                "max_points": sc.max_points if sc else max_points(item.task_type, iv.answer_key),
                "incomplete": bool(sc and sc.details.get("incomplete")),
                "rules_version": sc.rules_version if sc else None,
                # Review content is allowed after the exam.
                "explanation": iv.explanation,
            }
        )
    counted = [r for r in rows if r["scoring_status"] in ("scored", "invalid", "unanswered")]
    counted = [r for r in counted if r["max_points"] is not None]
    return {
        "attempt_id": str(a.id),
        "status": a.status,
        "items": rows,
        # Raw objective points only; Form-only and AI-pending items excluded.
        "objective_totals": {
            "points": sum(r["points"] for r in counted),
            "max_points": sum(r["max_points"] for r in counted),
            "items_counted": len(counted),
        },
        "estimate": None,
        "notice": "No 10-90 estimate yet: the calibration model is not validated. "
        "Scores here are unofficial and are not Pearson scores.",
    }


def _finalize(db: Session, a: ExamAttempt) -> None:
    """Scores every response of a just-submitted attempt exactly once.
    Idempotent: only runs for status 'submitted'; the caller commits."""
    if a.status != "submitted":
        return
    responses = db.scalars(select(ItemResponse).where(ItemResponse.attempt_id == a.id))
    for r in responses:
        if not has_answer(r.response):
            continue  # only metadata (e.g. the audio flag): unanswered
        iv = db.get(ItemVersion, r.item_version_id)
        item = db.get(Item, iv.item_id)
        try:
            result = score(item.task_type, iv.answer_key, r.response)
        except NotScorableHere:
            continue  # queued for the AI pipeline in later phases
        except (KeyError, TypeError, ValueError):
            # Recorded as invalid (not "scored"), with the item's real maximum
            # so the missed opportunity still counts in totals (R5).
            result = {
                "points": 0,
                "max_points": max_points(item.task_type, iv.answer_key) or 0,
                "gated": False,
                "details": {"invalid": True, "error": "malformed response"},
                "rules_version": OBJECTIVE_RULES_VERSION,
            }
        db.add(ItemScore(response_id=r.id, **result))
    a.status = "scored"
