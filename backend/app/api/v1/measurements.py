from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.schemas.body import MeasurementsIn, MeasurementsOut
from app.services import body as body_service

router = APIRouter(tags=["measurements"])


@router.get("/measurements", response_model=MeasurementsOut)
def read_measurements(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return body_service.get_measurements(db, user)


@router.put("/measurements", response_model=MeasurementsOut)
def write_measurements(
    data: MeasurementsIn,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return body_service.save_measurements(db, user, data)