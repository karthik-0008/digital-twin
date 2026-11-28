import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy.orm import Session

from app.models.profile import Profile
from app.schemas.account import ProfileIn


def get_profile(db: Session, user_id: uuid.UUID) -> Profile | None:
    return db.get(Profile, user_id)


def upsert_profile(db: Session, user_id: uuid.UUID, data: ProfileIn) -> Profile:
    profile = db.get(Profile, user_id)
    if profile is None:
        profile = Profile(user_id=user_id)
        db.add(profile)
    profile.name = data.name
    profile.age = data.age
    profile.gender = data.gender
    profile.country = data.country
    db.commit()
    db.refresh(profile)
    return profile


def set_measurements(
    db: Session, user_id: uuid.UUID, height_cm: float, weight_kg: float
) -> Profile | None:
    profile = db.get(Profile, user_id)
    if profile is None:
        return None
    profile.height_cm = height_cm
    profile.weight_kg = weight_kg
    db.commit()
    db.refresh(profile)
    return profile


def delete_profile(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Profile).where(Profile.user_id == user_id))
    db.commit()