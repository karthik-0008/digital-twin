from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.schemas.body import PreferencesIn, PreferencesOut
from app.services import body as body_service

router = APIRouter(tags=["preferences"])


@router.get("/preferences", response_model=PreferencesOut)
def read_preferences(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return body_service.get_preferences(db, user)


@router.put("/preferences", response_model=PreferencesOut)
def write_preferences(
    data: PreferencesIn,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return body_service.save_preferences(db, user, data)