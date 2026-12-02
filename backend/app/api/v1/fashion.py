from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.schemas.fashion import (
    RecommendationOut,
    RecommendationRequest,
    SkinProfileIn,
    SkinProfileOut,
)
from app.services import fashion as fashion_service

router = APIRouter(tags=["fashion"])


@router.post("/fashion/recommendations", response_model=RecommendationOut)
def recommendations(
    data: RecommendationRequest,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return fashion_service.recommend(db, user, data)


@router.get("/skin-profile", response_model=SkinProfileOut)
def read_skin_profile(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return fashion_service.get_skin_profile(db, user)


@router.put("/skin-profile", response_model=SkinProfileOut)
def write_skin_profile(
    data: SkinProfileIn,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return fashion_service.save_skin_profile(db, user, data.undertone)