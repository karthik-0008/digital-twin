import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy import func, select, update
from sqlalchemy.orm import Session

from app.models.avatar import Avatar, AvatarVersion

# These functions do not commit. The service decides when a whole change is complete.


def count_avatars(db: Session, user_id: uuid.UUID) -> int:
    stmt = select(func.count()).select_from(Avatar).where(Avatar.user_id == user_id)
    return db.scalar(stmt) or 0


def list_avatars(db: Session, user_id: uuid.UUID) -> list[Avatar]:
    stmt = (
        select(Avatar)
        .where(Avatar.user_id == user_id)
        .order_by(Avatar.is_active.desc(), Avatar.updated_at.desc())
    )
    return list(db.scalars(stmt))


def get_avatar(db: Session, user_id: uuid.UUID, avatar_id: uuid.UUID) -> Avatar | None:
    stmt = select(Avatar).where(Avatar.id == avatar_id, Avatar.user_id == user_id)
    return db.scalars(stmt).first()


def most_recent_avatar(db: Session, user_id: uuid.UUID) -> Avatar | None:
    stmt = (
        select(Avatar)
        .where(Avatar.user_id == user_id)
        .order_by(Avatar.updated_at.desc(), Avatar.created_at.desc())
        .limit(1)
    )
    return db.scalars(stmt).first()


def deactivate_all(db: Session, user_id: uuid.UUID) -> None:
    db.execute(
        update(Avatar)
        .where(Avatar.user_id == user_id, Avatar.is_active.is_(True))
        .values(is_active=False)
    )


def add_version(db: Session, avatar: Avatar) -> None:
    db.add(
        AvatarVersion(
            avatar_id=avatar.id, params=avatar.params, schema_version=avatar.schema_version
        )
    )
    db.flush()


def prune_versions(db: Session, avatar_id: uuid.UUID, keep: int) -> None:
    stmt = (
        select(AvatarVersion.id)
        .where(AvatarVersion.avatar_id == avatar_id)
        .order_by(AvatarVersion.created_at.desc())
        .offset(keep)
    )
    old_ids = list(db.scalars(stmt))
    if old_ids:
        db.execute(sa_delete(AvatarVersion).where(AvatarVersion.id.in_(old_ids)))


def list_versions(db: Session, avatar_id: uuid.UUID) -> list[AvatarVersion]:
    stmt = (
        select(AvatarVersion)
        .where(AvatarVersion.avatar_id == avatar_id)
        .order_by(AvatarVersion.created_at.desc())
    )
    return list(db.scalars(stmt))


def delete_versions(db: Session, avatar_id: uuid.UUID) -> None:
    db.execute(sa_delete(AvatarVersion).where(AvatarVersion.avatar_id == avatar_id))


def delete_all_for_user(db: Session, user_id: uuid.UUID) -> None:
    mine = select(Avatar.id).where(Avatar.user_id == user_id)
    db.execute(sa_delete(AvatarVersion).where(AvatarVersion.avatar_id.in_(mine)))
    db.execute(sa_delete(Avatar).where(Avatar.user_id == user_id))
    db.commit()