import uuid

from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.models.avatar import Avatar, AvatarVersion
from app.repositories import avatars as repo
from app.schemas.avatar import AvatarCreate, AvatarUpdate
from app.services.profiles import require_consent

MAX_AVATARS = 10
MAX_VERSIONS = 20
SCHEMA_VERSION = 2


def _get_or_404(db: Session, user: AuthUser, avatar_id: uuid.UUID) -> Avatar:
    avatar = repo.get_avatar(db, user.id, avatar_id)
    if avatar is None:
        # Someone else's avatar looks exactly like a missing one.
        raise AppError("avatar_not_found", "Avatar not found", 404)
    return avatar


def list_avatars(db: Session, user: AuthUser) -> list[Avatar]:
    return repo.list_avatars(db, user.id)


def get_avatar(db: Session, user: AuthUser, avatar_id: uuid.UUID) -> Avatar:
    return _get_or_404(db, user, avatar_id)


def create_avatar(db: Session, user: AuthUser, data: AvatarCreate) -> Avatar:
    require_consent(db, user)
    existing = repo.count_avatars(db, user.id)
    if existing >= MAX_AVATARS:
        raise AppError(
            "avatar_limit_reached",
            f"You can keep up to {MAX_AVATARS} avatars. Delete one to add another.",
            409,
        )
    make_active = data.make_active or existing == 0
    if make_active:
        repo.deactivate_all(db, user.id)
    avatar = Avatar(
        user_id=user.id,
        name=data.name,
        params=data.params.model_dump(),
        schema_version=SCHEMA_VERSION,
        is_active=make_active,
    )
    db.add(avatar)
    db.commit()
    db.refresh(avatar)
    return avatar


def update_avatar(db: Session, user: AuthUser, avatar_id: uuid.UUID, data: AvatarUpdate) -> Avatar:
    require_consent(db, user)
    avatar = _get_or_404(db, user, avatar_id)
    if data.params is not None:
        new_params = data.params.model_dump()
        if new_params != avatar.params:
            repo.add_version(db, avatar)  # keep the numbers from before this change
            avatar.params = new_params
            avatar.schema_version = SCHEMA_VERSION
            repo.prune_versions(db, avatar.id, MAX_VERSIONS)
    if data.name is not None:
        avatar.name = data.name
    db.commit()
    db.refresh(avatar)
    return avatar


def activate_avatar(db: Session, user: AuthUser, avatar_id: uuid.UUID) -> Avatar:
    avatar = _get_or_404(db, user, avatar_id)
    if not avatar.is_active:
        repo.deactivate_all(db, user.id)
        avatar.is_active = True
        db.commit()
        db.refresh(avatar)
    return avatar


def delete_avatar(db: Session, user: AuthUser, avatar_id: uuid.UUID) -> None:
    avatar = _get_or_404(db, user, avatar_id)
    was_active = avatar.is_active
    repo.delete_versions(db, avatar.id)
    db.delete(avatar)
    db.flush()
    if was_active:
        successor = repo.most_recent_avatar(db, user.id)
        if successor is not None:
            successor.is_active = True
    db.commit()


def list_versions(db: Session, user: AuthUser, avatar_id: uuid.UUID) -> list[AvatarVersion]:
    avatar = _get_or_404(db, user, avatar_id)
    return repo.list_versions(db, avatar.id)