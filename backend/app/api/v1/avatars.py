import uuid

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.schemas.avatar import (
    AvatarCreate,
    AvatarOut,
    AvatarUpdate,
    AvatarVersionOut,
)
from app.services import avatars as avatar_service

router = APIRouter(tags=["avatars"])


@router.get("/avatars", response_model=list[AvatarOut])
def list_my_avatars(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return avatar_service.list_avatars(db, user)


@router.post("/avatars", response_model=AvatarOut, status_code=201)
def create_my_avatar(
    data: AvatarCreate,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return avatar_service.create_avatar(db, user, data)


@router.get("/avatars/{avatar_id}", response_model=AvatarOut)
def read_my_avatar(
    avatar_id: uuid.UUID,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return avatar_service.get_avatar(db, user, avatar_id)


@router.put("/avatars/{avatar_id}", response_model=AvatarOut)
def update_my_avatar(
    avatar_id: uuid.UUID,
    data: AvatarUpdate,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return avatar_service.update_avatar(db, user, avatar_id, data)


@router.post("/avatars/{avatar_id}/activate", response_model=AvatarOut)
def activate_my_avatar(
    avatar_id: uuid.UUID,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return avatar_service.activate_avatar(db, user, avatar_id)


@router.delete("/avatars/{avatar_id}")
def delete_my_avatar(
    avatar_id: uuid.UUID,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    avatar_service.delete_avatar(db, user, avatar_id)
    return {"status": "deleted"}


@router.get("/avatars/{avatar_id}/versions", response_model=list[AvatarVersionOut])
def list_my_avatar_versions(
    avatar_id: uuid.UUID,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return avatar_service.list_versions(db, user, avatar_id)