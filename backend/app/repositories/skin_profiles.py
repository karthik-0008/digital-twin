import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy.orm import Session

from app.models.skin_profile import SkinProfile


def get_skin_profile(db: Session, user_id: uuid.UUID) -> SkinProfile | None:
    return db.get(SkinProfile, user_id)


def set_undertone(db: Session, user_id: uuid.UUID, undertone: str | None) -> SkinProfile:
    row = db.get(SkinProfile, user_id)
    if row is None:
        row = SkinProfile(user_id=user_id)
        db.add(row)
    row.undertone = undertone
    db.commit()
    db.refresh(row)
    return row


def delete_skin_profile(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(SkinProfile).where(SkinProfile.user_id == user_id))
    db.commit()