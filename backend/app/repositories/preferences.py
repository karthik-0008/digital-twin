import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy.orm import Session

from app.models.preferences import Preferences
from app.schemas.body import PreferencesIn


def get_preferences(db: Session, user_id: uuid.UUID) -> Preferences | None:
    return db.get(Preferences, user_id)


def upsert_preferences(db: Session, user_id: uuid.UUID, data: PreferencesIn) -> Preferences:
    prefs = db.get(Preferences, user_id)
    if prefs is None:
        prefs = Preferences(user_id=user_id)
        db.add(prefs)
    prefs.clothing_styles = list(data.clothing_styles)
    prefs.categories = list(data.categories)
    prefs.budget_min = data.budget_min
    prefs.budget_max = data.budget_max
    prefs.currency = data.currency
    db.commit()
    db.refresh(prefs)
    return prefs


def delete_preferences(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Preferences).where(Preferences.user_id == user_id))
    db.commit()