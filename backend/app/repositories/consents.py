import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.consent import Consent


def add_consent(
    db: Session, user_id: uuid.UUID, consent_type: str, version: str, granted: bool
) -> Consent:
    consent = Consent(user_id=user_id, type=consent_type, version=version, granted=granted)
    db.add(consent)
    db.commit()
    db.refresh(consent)
    return consent


def list_consents(db: Session, user_id: uuid.UUID) -> list[Consent]:
    stmt = select(Consent).where(Consent.user_id == user_id).order_by(Consent.granted_at.desc())
    return list(db.scalars(stmt))


def has_active_consent(db: Session, user_id: uuid.UUID, consent_type: str) -> bool:
    stmt = (
        select(Consent)
        .where(Consent.user_id == user_id, Consent.type == consent_type)
        .order_by(Consent.granted_at.desc())
        .limit(1)
    )
    latest = db.scalars(stmt).first()
    return bool(latest and latest.granted)


def delete_all_consents(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Consent).where(Consent.user_id == user_id))
    db.commit()