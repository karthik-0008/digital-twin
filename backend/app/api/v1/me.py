from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.core.config import Settings, get_settings
from app.db.session import get_db
from app.schemas.account import MeOut
from app.services import accounts
from app.services import profiles as profile_service

router = APIRouter(tags=["account"])


@router.get("/me", response_model=MeOut)
def read_me(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return profile_service.build_me(db, user)


@router.delete("/me")
def delete_me(
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
    settings: Settings = Depends(get_settings),
):
    accounts.delete_account(db, user, settings)
    return {"status": "deleted"}