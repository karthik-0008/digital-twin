from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.repositories import preferences as preferences_repo
from app.repositories import profiles
from app.schemas.body import (
    MeasurementsIn,
    MeasurementsOut,
    PreferencesIn,
    PreferencesOut,
    empty_preferences,
)
from app.services.bmi import measurements_from_profile
from app.services.profiles import require_consent


def get_measurements(db: Session, user: AuthUser) -> MeasurementsOut:
    return measurements_from_profile(profiles.get_profile(db, user.id))


def save_measurements(db: Session, user: AuthUser, data: MeasurementsIn) -> MeasurementsOut:
    require_consent(db, user)
    profile = profiles.set_measurements(
        db, user.id, round(data.height_cm, 1), round(data.weight_kg, 1)
    )
    if profile is None:
        raise AppError("profile_not_found", "Create your profile before adding measurements", 404)
    return measurements_from_profile(profile)


def get_preferences(db: Session, user: AuthUser) -> PreferencesOut:
    prefs = preferences_repo.get_preferences(db, user.id)
    return PreferencesOut.model_validate(prefs) if prefs else empty_preferences()


def save_preferences(db: Session, user: AuthUser, data: PreferencesIn) -> PreferencesOut:
    require_consent(db, user)
    prefs = preferences_repo.upsert_preferences(db, user.id, data)
    return PreferencesOut.model_validate(prefs)