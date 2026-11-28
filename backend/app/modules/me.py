from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..auth import Principal, get_principal
from ..db import get_db
from ..models import CONSENT_PURPOSES, AppUser, ConsentRecord
from .schemas import ConsentIn, MeOut, MePatch

router = APIRouter(prefix="/v1/me", tags=["me"])


def _me(user: AppUser, p: Principal) -> MeOut:
    return MeOut(
        id=user.id,
        roles=sorted(p.roles),
        ui_locale=user.ui_locale,
        explanation_locale=user.explanation_locale,
        pronunciation_variety=user.pronunciation_variety,
    )


@router.get("")
def get_me(p: Principal = Depends(get_principal), db: Session = Depends(get_db)) -> MeOut:
    return _me(db.get(AppUser, p.user_id), p)


@router.patch("")
def patch_me(
    body: MePatch, p: Principal = Depends(get_principal), db: Session = Depends(get_db)
) -> MeOut:
    user = db.get(AppUser, p.user_id)
    for k, v in body.model_dump(exclude_none=True).items():
        setattr(user, k, v)
    db.commit()
    return _me(user, p)


@router.post("/consents", status_code=201)
def record_consent(
    body: ConsentIn, p: Principal = Depends(get_principal), db: Session = Depends(get_db)
) -> dict:
    if body.purpose not in CONSENT_PURPOSES:
        raise HTTPException(422, f"purpose must be one of {CONSENT_PURPOSES}")
    db.add(ConsentRecord(user_id=p.user_id, **body.model_dump()))
    db.commit()
    return current_consents(p, db)


@router.get("/consents")
def current_consents(p: Principal = Depends(get_principal), db: Session = Depends(get_db)) -> dict:
    latest: dict[str, dict] = {}
    for c in db.scalars(
        select(ConsentRecord)
        .where(ConsentRecord.user_id == p.user_id)
        .order_by(ConsentRecord.created_at, ConsentRecord.id)
    ):
        latest[c.purpose] = {"granted": c.granted, "version": c.version}
    return latest
