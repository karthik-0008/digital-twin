from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.schemas.account import ProfileIn, ProfileOut
from app.services import profiles as profile_service

router = APIRouter(tags=["profile"])


@router.get("/profile", response_model=ProfileOut)
def read_profile(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return profile_service.get_profile_or_404(db, user)


@router.put("/profile", response_model=ProfileOut)
def write_profile(
    data: ProfileIn,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return profile_service.save_profile(db, user, data)