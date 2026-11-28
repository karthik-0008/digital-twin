from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.repositories import consents
from app.schemas.account import ConsentIn, ConsentOut

router = APIRouter(tags=["consents"])


@router.get("/consents", response_model=list[ConsentOut])
def list_my_consents(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return consents.list_consents(db, user.id)


@router.post("/consents", response_model=ConsentOut, status_code=201)
def record_consent(
    data: ConsentIn,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return consents.add_consent(db, user.id, data.type, data.version, data.granted)