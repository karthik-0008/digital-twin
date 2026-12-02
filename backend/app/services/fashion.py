from dataclasses import asdict

from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.engines.fashion.engine import recommend as run_engine
from app.engines.fashion.types import BodyInfo, FashionInputs
from app.models.avatar import Avatar
from app.repositories import avatars as avatars_repo
from app.repositories import preferences as preferences_repo
from app.repositories import profiles as profiles_repo
from app.repositories import skin_profiles as skin_repo
from app.schemas.fashion import (
    RecommendationOut,
    RecommendationRequest,
    SkinProfileOut,
)
from app.services.profiles import require_consent


def get_skin_profile(db: Session, user: AuthUser) -> SkinProfileOut:
    row = skin_repo.get_skin_profile(db, user.id)
    return SkinProfileOut(undertone=row.undertone if row else None)


def save_skin_profile(db: Session, user: AuthUser, undertone: str | None) -> SkinProfileOut:
    require_consent(db, user)
    row = skin_repo.set_undertone(db, user.id, undertone)
    return SkinProfileOut(undertone=row.undertone)


def _avatar_facts(avatar: Avatar | None):
    """Skin tone, proportions and height from the avatar. Weight is deliberately not read."""
    if avatar is None:
        return None, None, None
    try:
        params = avatar.params
        b = params["body"]
        body = BodyInfo(
            shoulder_cm=float(b["shoulder_cm"]),
            chest_cm=float(b["chest_cm"]),
            waist_cm=float(b["waist_cm"]),
            hip_cm=float(b["hip_cm"]),
            body_shape=str(b.get("body_shape", "custom")),
        )
        return body, str(params["appearance"]["skin_tone"]), float(b["height_cm"])
    except (KeyError, TypeError, ValueError):
        return None, None, None


def recommend(db: Session, user: AuthUser, data: RecommendationRequest) -> RecommendationOut:
    require_consent(db, user)

    if data.avatar_id is not None:
        avatar = avatars_repo.get_avatar(db, user.id, data.avatar_id)
        if avatar is None:
            raise AppError("avatar_not_found", "Avatar not found", 404)
    else:
        avatar = next((a for a in avatars_repo.list_avatars(db, user.id) if a.is_active), None)

    body, skin_hex, avatar_height = _avatar_facts(avatar)
    profile = profiles_repo.get_profile(db, user.id)
    prefs = preferences_repo.get_preferences(db, user.id)
    skin = skin_repo.get_skin_profile(db, user.id)

    height = profile.height_cm if profile and profile.height_cm else avatar_height

    inputs = FashionInputs(
        occasion=data.occasion,
        weather=data.weather,
        focus=data.focus,
        undertone=skin.undertone if skin else None,
        skin_hex=skin_hex,
        body=body,
        height_cm=height,
        styles=tuple(prefs.clothing_styles) if prefs else (),
        categories=tuple(prefs.categories) if prefs else (),
        budget_min=prefs.budget_min if prefs else None,
        budget_max=prefs.budget_max if prefs else None,
        currency=prefs.currency if prefs else "INR",
    )
    return RecommendationOut.model_validate(asdict(run_engine(inputs)))