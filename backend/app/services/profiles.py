from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.models.profile import Profile
from app.repositories import consents, profiles
from app.repositories import preferences as preferences_repo
from app.schemas.account import MeOut, ProfileIn, ProfileOut
from app.schemas.body import PreferencesOut
from app.services.bmi import measurements_from_profile

DATA_PROCESSING = "data_processing"


def require_consent(db: Session, user: AuthUser) -> None:
    if not consents.has_active_consent(db, user.id, DATA_PROCESSING):
        raise AppError(
            "consent_required",
            "Data processing consent is required before saving your data",
            403,
        )


def save_profile(db: Session, user: AuthUser, data: ProfileIn) -> Profile:
    require_consent(db, user)
    return profiles.upsert_profile(db, user.id, data)


def get_profile_or_404(db: Session, user: AuthUser) -> Profile:
    profile = profiles.get_profile(db, user.id)
    if profile is None:
        raise AppError("profile_not_found", "Profile not found", 404)
    return profile


def build_me(db: Session, user: AuthUser) -> MeOut:
    profile = profiles.get_profile(db, user.id)
    prefs = preferences_repo.get_preferences(db, user.id)
    return MeOut(
        id=user.id,
        email=user.email,
        profile=ProfileOut.model_validate(profile) if profile else None,
        data_processing_consent=consents.has_active_consent(db, user.id, DATA_PROCESSING),
        measurements=measurements_from_profile(profile),
        preferences=PreferencesOut.model_validate(prefs) if prefs else None,
    )