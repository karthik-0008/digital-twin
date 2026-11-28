# =====================================================================
# setup-sprint3.ps1
# Sprint 3: measurements (height, weight), BMI, style preferences and budget.
# Adds/updates files, updates the database (alembic upgrade head runs against your
# Supabase database), runs all tests. No new libraries are needed.
#
# HOW TO RUN (PowerShell, from the project root = folder containing backend and frontend):
#   powershell -ExecutionPolicy Bypass -File .\setup-sprint3.ps1
# Safe to run again: files are overwritten.
# =====================================================================
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root "backend")) -or -not (Test-Path (Join-Path $root "frontend"))) {
  throw "Run this from the project root (the folder that contains backend and frontend)."
}
if (-not (Test-Path (Join-Path $root "backend\alembic\versions\0001_profiles_and_consents.py"))) {
  throw "Sprint 2 files not found. Run setup-sprint2.ps1 first."
}
Write-Host "Project root: $root" -ForegroundColor Cyan

function W($p, $c) {
  $full = Join-Path $root $p
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding $false))
}

Write-Host "[1/5] Writing project files..." -ForegroundColor Cyan
W "README.md" @'
# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (done)
- Sprint 2: registration, login, consent, profile, account deletion (done)
- Sprint 3: measurements, BMI, style preferences and budget (this sprint)
- Planned, not implemented: avatar saving, recommendations, skincare, try-on, shopping

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m alembic upgrade head      (creates/updates database tables)
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.
'@

W "backend\alembic\versions\0002_measurements_and_preferences.py" @'
"""measurements on profiles and preferences table

Revision ID: 0002
Revises: 0001
Create Date: 2026-11-29
"""
import sqlalchemy as sa
from alembic import op

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("profiles", sa.Column("height_cm", sa.Float(), nullable=True))
    op.add_column("profiles", sa.Column("weight_kg", sa.Float(), nullable=True))
    op.create_check_constraint(
        "ck_profiles_height", "profiles", "height_cm IS NULL OR (height_cm >= 100 AND height_cm <= 250)"
    )
    op.create_check_constraint(
        "ck_profiles_weight", "profiles", "weight_kg IS NULL OR (weight_kg >= 20 AND weight_kg <= 300)"
    )

    op.create_table(
        "preferences",
        sa.Column("user_id", sa.Uuid(), primary_key=True),
        sa.Column("clothing_styles", sa.JSON(), nullable=False, server_default=sa.text("'[]'::json")),
        sa.Column("categories", sa.JSON(), nullable=False, server_default=sa.text("'[]'::json")),
        sa.Column("budget_min", sa.Integer(), nullable=True),
        sa.Column("budget_max", sa.Integer(), nullable=True),
        sa.Column("currency", sa.String(3), nullable=False, server_default="INR"),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
        sa.CheckConstraint("budget_min IS NULL OR budget_min >= 0", name="ck_preferences_budget_min"),
        sa.CheckConstraint("budget_max IS NULL OR budget_max >= 0", name="ck_preferences_budget_max"),
        sa.CheckConstraint(
            "budget_min IS NULL OR budget_max IS NULL OR budget_max >= budget_min",
            name="ck_preferences_budget_order",
        ),
    )
    op.execute("ALTER TABLE preferences ENABLE ROW LEVEL SECURITY")


def downgrade() -> None:
    op.drop_table("preferences")
    op.drop_constraint("ck_profiles_weight", "profiles", type_="check")
    op.drop_constraint("ck_profiles_height", "profiles", type_="check")
    op.drop_column("profiles", "weight_kg")
    op.drop_column("profiles", "height_cm")
'@

W "backend\app\api\v1\measurements.py" @'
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
'@

W "backend\app\api\v1\preferences.py" @'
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
'@

W "backend\app\api\v1\router.py" @'
from fastapi import APIRouter

from app.api.v1 import consents, health, me, measurements, preferences, profile

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(profile.router)
api_router.include_router(consents.router)
api_router.include_router(measurements.router)
api_router.include_router(preferences.router)
'@

W "backend\app\models\__init__.py" @'
"""Database models. Import them here so Base.metadata knows every table."""
from app.models.consent import Consent
from app.models.preferences import Preferences
from app.models.profile import Profile

__all__ = ["Consent", "Preferences", "Profile"]
'@

W "backend\app\models\preferences.py" @'
import uuid
from datetime import datetime

from sqlalchemy import JSON, DateTime, Integer, String, Uuid, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


class Preferences(Base):
    """Style preferences and budget. One row per user (user_id = auth.users.id)."""

    __tablename__ = "preferences"

    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True)
    clothing_styles: Mapped[list[str]] = mapped_column(JSON, default=list)
    categories: Mapped[list[str]] = mapped_column(JSON, default=list)
    budget_min: Mapped[int | None] = mapped_column(Integer, nullable=True)
    budget_max: Mapped[int | None] = mapped_column(Integer, nullable=True)
    currency: Mapped[str] = mapped_column(String(3), default="INR")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )
'@

W "backend\app\models\profile.py" @'
import uuid
from datetime import datetime

from sqlalchemy import DateTime, Float, Integer, String, Uuid, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


class Profile(Base):
    """One row per user. user_id is the Supabase auth user id (auth.users.id)."""

    __tablename__ = "profiles"

    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    age: Mapped[int] = mapped_column(Integer)
    gender: Mapped[str | None] = mapped_column(String(20), nullable=True)
    country: Mapped[str] = mapped_column(String(60))
    height_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    weight_kg: Mapped[float | None] = mapped_column(Float, nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )
'@

W "backend\app\repositories\preferences.py" @'
import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy.orm import Session

from app.models.preferences import Preferences
from app.schemas.body import PreferencesIn


def get_preferences(db: Session, user_id: uuid.UUID) -> Preferences | None:
    return db.get(Preferences, user_id)


def upsert_preferences(db: Session, user_id: uuid.UUID, data: PreferencesIn) -> Preferences:
    prefs = db.get(Preferences, user_id)
    if prefs is None:
        prefs = Preferences(user_id=user_id)
        db.add(prefs)
    prefs.clothing_styles = list(data.clothing_styles)
    prefs.categories = list(data.categories)
    prefs.budget_min = data.budget_min
    prefs.budget_max = data.budget_max
    prefs.currency = data.currency
    db.commit()
    db.refresh(prefs)
    return prefs


def delete_preferences(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Preferences).where(Preferences.user_id == user_id))
    db.commit()
'@

W "backend\app\repositories\profiles.py" @'
import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy.orm import Session

from app.models.profile import Profile
from app.schemas.account import ProfileIn


def get_profile(db: Session, user_id: uuid.UUID) -> Profile | None:
    return db.get(Profile, user_id)


def upsert_profile(db: Session, user_id: uuid.UUID, data: ProfileIn) -> Profile:
    profile = db.get(Profile, user_id)
    if profile is None:
        profile = Profile(user_id=user_id)
        db.add(profile)
    profile.name = data.name
    profile.age = data.age
    profile.gender = data.gender
    profile.country = data.country
    db.commit()
    db.refresh(profile)
    return profile


def set_measurements(
    db: Session, user_id: uuid.UUID, height_cm: float, weight_kg: float
) -> Profile | None:
    profile = db.get(Profile, user_id)
    if profile is None:
        return None
    profile.height_cm = height_cm
    profile.weight_kg = weight_kg
    db.commit()
    db.refresh(profile)
    return profile


def delete_profile(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Profile).where(Profile.user_id == user_id))
    db.commit()
'@

W "backend\app\schemas\account.py" @'
import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.body import MeasurementsOut, PreferencesOut

Gender = Literal["female", "male", "other", "prefer_not_to_say"]


class ProfileIn(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str = Field(min_length=1, max_length=80)
    age: int = Field(ge=18, le=120)
    gender: Gender | None = None
    country: str = Field(min_length=2, max_length=60)


class ProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    user_id: uuid.UUID
    name: str
    age: int
    gender: str | None
    country: str


class ConsentIn(BaseModel):
    type: Literal["data_processing"]
    version: str = Field(min_length=1, max_length=20)
    granted: bool


class ConsentOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    type: str
    version: str
    granted: bool
    granted_at: datetime


class MeOut(BaseModel):
    id: uuid.UUID
    email: str | None
    profile: ProfileOut | None
    data_processing_consent: bool
    measurements: MeasurementsOut
    preferences: PreferencesOut | None
'@

W "backend\app\schemas\body.py" @'
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

Style = Literal[
    "casual", "smart_casual", "formal", "streetwear", "ethnic", "sporty", "minimalist", "party"
]
Category = Literal[
    "shirts",
    "t_shirts",
    "trousers",
    "jeans",
    "jackets",
    "dresses",
    "ethnic_wear",
    "western_wear",
    "footwear",
    "accessories",
]
Currency = Literal["INR", "USD", "EUR", "GBP"]


class MeasurementsIn(BaseModel):
    height_cm: float = Field(ge=100, le=250)
    weight_kg: float = Field(ge=20, le=300)


class MeasurementsOut(BaseModel):
    height_cm: float | None = None
    weight_kg: float | None = None
    bmi: float | None = None


class PreferencesIn(BaseModel):
    clothing_styles: list[Style] = Field(default_factory=list, max_length=8)
    categories: list[Category] = Field(default_factory=list, max_length=10)
    budget_min: int | None = Field(default=None, ge=0, le=10_000_000)
    budget_max: int | None = Field(default=None, ge=0, le=10_000_000)
    currency: Currency = "INR"

    @field_validator("clothing_styles", "categories")
    @classmethod
    def remove_duplicates(cls, value: list[str]) -> list[str]:
        return list(dict.fromkeys(value))

    @model_validator(mode="after")
    def budget_range_is_ordered(self):
        if (
            self.budget_min is not None
            and self.budget_max is not None
            and self.budget_max < self.budget_min
        ):
            raise ValueError("budget_max must be at least budget_min")
        return self


class PreferencesOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    clothing_styles: list[str]
    categories: list[str]
    budget_min: int | None
    budget_max: int | None
    currency: str


def empty_preferences() -> PreferencesOut:
    return PreferencesOut(
        clothing_styles=[], categories=[], budget_min=None, budget_max=None, currency="INR"
    )
'@

W "backend\app\services\accounts.py" @'
import logging
import uuid

import httpx
from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.config import Settings
from app.core.errors import AppError
from app.repositories import consents, profiles
from app.repositories import preferences as preferences_repo

logger = logging.getLogger("app.accounts")


def delete_auth_user(user_id: uuid.UUID, settings: Settings) -> None:
    """Delete the login itself at Supabase. Needs the server-only service key."""
    base = settings.supabase_base_url
    key = settings.supabase_service_role_key
    if not base or not key:
        raise AppError(
            "account_deletion_not_configured",
            "Account deletion is not configured on the server",
            503,
        )
    headers = {"apikey": key}
    if key.count(".") == 2:  # legacy JWT-style service key also goes in Authorization
        headers["Authorization"] = f"Bearer {key}"
    try:
        resp = httpx.delete(f"{base}/auth/v1/admin/users/{user_id}", headers=headers, timeout=10.0)
    except httpx.HTTPError:
        logger.exception("Auth provider unreachable during account deletion")
        raise AppError("account_deletion_failed", "Could not delete the account right now", 502)
    if resp.status_code not in (200, 204, 404):
        logger.error("Account deletion failed with status %s", resp.status_code)
        raise AppError("account_deletion_failed", "Could not delete the account right now", 502)


def delete_account(db: Session, user: AuthUser, settings: Settings) -> None:
    # Login first: if this fails nothing is removed and the user can retry.
    delete_auth_user(user.id, settings)
    preferences_repo.delete_preferences(db, user.id)
    profiles.delete_profile(db, user.id)
    consents.delete_all_consents(db, user.id)
'@

W "backend\app\services\bmi.py" @'
from app.models.profile import Profile
from app.schemas.body import MeasurementsOut


def calculate_bmi(weight_kg: float | None, height_cm: float | None) -> float | None:
    """BMI = weight (kg) / height (m)^2, one decimal. Never stored; calculated on read."""
    if not weight_kg or not height_cm:
        return None
    metres = height_cm / 100
    return round(weight_kg / (metres * metres), 1)


def measurements_from_profile(profile: Profile | None) -> MeasurementsOut:
    if profile is None:
        return MeasurementsOut()
    return MeasurementsOut(
        height_cm=profile.height_cm,
        weight_kg=profile.weight_kg,
        bmi=calculate_bmi(profile.weight_kg, profile.height_cm),
    )
'@

W "backend\app\services\body.py" @'
from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.repositories import preferences as preferences_repo
from app.repositories import profiles
from app.schemas.body import (
    MeasurementsIn,
    MeasurementsOut,
    PreferencesIn,
    PreferencesOut,
    empty_preferences,
)
from app.services.bmi import measurements_from_profile
from app.services.profiles import require_consent


def get_measurements(db: Session, user: AuthUser) -> MeasurementsOut:
    return measurements_from_profile(profiles.get_profile(db, user.id))


def save_measurements(db: Session, user: AuthUser, data: MeasurementsIn) -> MeasurementsOut:
    require_consent(db, user)
    profile = profiles.set_measurements(
        db, user.id, round(data.height_cm, 1), round(data.weight_kg, 1)
    )
    if profile is None:
        raise AppError("profile_not_found", "Create your profile before adding measurements", 404)
    return measurements_from_profile(profile)


def get_preferences(db: Session, user: AuthUser) -> PreferencesOut:
    prefs = preferences_repo.get_preferences(db, user.id)
    return PreferencesOut.model_validate(prefs) if prefs else empty_preferences()


def save_preferences(db: Session, user: AuthUser, data: PreferencesIn) -> PreferencesOut:
    require_consent(db, user)
    prefs = preferences_repo.upsert_preferences(db, user.id, data)
    return PreferencesOut.model_validate(prefs)
'@

W "backend\app\services\profiles.py" @'
from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.models.profile import Profile
from app.repositories import consents, profiles
from app.repositories import preferences as preferences_repo
from app.schemas.account import MeOut, ProfileIn, ProfileOut
from app.schemas.body import PreferencesOut
from app.services.bmi import measurements_from_profile

DATA_PROCESSING = "data_processing"


def require_consent(db: Session, user: AuthUser) -> None:
    if not consents.has_active_consent(db, user.id, DATA_PROCESSING):
        raise AppError(
            "consent_required",
            "Data processing consent is required before saving your data",
            403,
        )


def save_profile(db: Session, user: AuthUser, data: ProfileIn) -> Profile:
    require_consent(db, user)
    return profiles.upsert_profile(db, user.id, data)


def get_profile_or_404(db: Session, user: AuthUser) -> Profile:
    profile = profiles.get_profile(db, user.id)
    if profile is None:
        raise AppError("profile_not_found", "Profile not found", 404)
    return profile


def build_me(db: Session, user: AuthUser) -> MeOut:
    profile = profiles.get_profile(db, user.id)
    prefs = preferences_repo.get_preferences(db, user.id)
    return MeOut(
        id=user.id,
        email=user.email,
        profile=ProfileOut.model_validate(profile) if profile else None,
        data_processing_consent=consents.has_active_consent(db, user.id, DATA_PROCESSING),
        measurements=measurements_from_profile(profile),
        preferences=PreferencesOut.model_validate(prefs) if prefs else None,
    )
'@

W "backend\tests\test_bmi.py" @'
from app.services.bmi import calculate_bmi


def test_known_values():
    assert calculate_bmi(68, 172) == 23.0
    assert calculate_bmi(70, 175) == 22.9
    assert calculate_bmi(100, 180) == 30.9


def test_missing_values_give_none():
    assert calculate_bmi(None, 170) is None
    assert calculate_bmi(70, None) is None
    assert calculate_bmi(0, 170) is None
    assert calculate_bmi(70, 0) is None


def test_result_has_one_decimal():
    assert calculate_bmi(65.5, 170.5) == round(65.5 / (1.705**2), 1)
'@

W "backend\tests\test_body_api.py" @'
from tests.conftest import CONSENT, USER_B, VALID_PROFILE

GOOD_MEASUREMENTS = {"height_cm": 172, "weight_kg": 68}
GOOD_PREFS = {
    "clothing_styles": ["casual", "formal"],
    "categories": ["shirts", "jeans"],
    "budget_min": 500,
    "budget_max": 3000,
    "currency": "INR",
}


def setup_profile(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)


# ---------------- measurements ----------------


def test_measurements_empty_before_saving(ctx):
    r = ctx.client.get("/api/v1/measurements")
    assert r.status_code == 200
    assert r.json() == {"height_cm": None, "weight_kg": None, "bmi": None}


def test_measurements_need_a_profile(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "profile_not_found"


def test_measurements_need_consent(ctx):
    setup_profile(ctx)
    ctx.client.post("/api/v1/consents", json=dict(CONSENT, granted=False))
    r = ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_measurements_roundtrip_with_bmi(ctx):
    setup_profile(ctx)
    r = ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    assert r.status_code == 200
    assert r.json() == {"height_cm": 172.0, "weight_kg": 68.0, "bmi": 23.0}
    assert ctx.client.get("/api/v1/measurements").json()["bmi"] == 23.0


def test_inputs_are_rounded_to_one_decimal(ctx):
    setup_profile(ctx)
    r = ctx.client.put("/api/v1/measurements", json={"height_cm": 172.46, "weight_kg": 68.04})
    assert r.json()["height_cm"] == 172.5
    assert r.json()["weight_kg"] == 68.0


def test_out_of_range_measurements_are_rejected(ctx):
    setup_profile(ctx)
    bad = [
        {"height_cm": 99, "weight_kg": 68},
        {"height_cm": 251, "weight_kg": 68},
        {"height_cm": 172, "weight_kg": 19},
        {"height_cm": 172, "weight_kg": 301},
        {"height_cm": "tall", "weight_kg": 68},
        {"height_cm": 172},
    ]
    for body in bad:
        r = ctx.client.put("/api/v1/measurements", json=body)
        assert r.status_code == 422, body
        assert r.json()["error"]["code"] == "validation_error"


def test_saving_profile_basics_keeps_measurements(ctx):
    setup_profile(ctx)
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="Changed"))
    assert ctx.client.get("/api/v1/measurements").json()["height_cm"] == 172.0


def test_me_includes_measurements_and_bmi(ctx):
    setup_profile(ctx)
    before = ctx.client.get("/api/v1/me").json()
    assert before["measurements"]["bmi"] is None
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    after = ctx.client.get("/api/v1/me").json()
    assert after["measurements"] == {"height_cm": 172.0, "weight_kg": 68.0, "bmi": 23.0}


def test_measurements_are_private_to_each_user(ctx):
    setup_profile(ctx)
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/measurements").json()["bmi"] is None


# ---------------- preferences ----------------


def test_preferences_default_to_empty(ctx):
    r = ctx.client.get("/api/v1/preferences")
    assert r.status_code == 200
    assert r.json() == {
        "clothing_styles": [],
        "categories": [],
        "budget_min": None,
        "budget_max": None,
        "currency": "INR",
    }
    assert ctx.client.get("/api/v1/me").json()["preferences"] is None


def test_preferences_need_consent(ctx):
    r = ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    assert r.status_code == 403


def test_preferences_roundtrip(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    assert r.status_code == 200
    assert r.json() == GOOD_PREFS
    assert ctx.client.get("/api/v1/preferences").json() == GOOD_PREFS
    assert ctx.client.get("/api/v1/me").json()["preferences"] == GOOD_PREFS


def test_preferences_update_replaces_previous_values(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    r = ctx.client.put("/api/v1/preferences", json={"clothing_styles": ["sporty"], "currency": "USD"})
    assert r.json()["clothing_styles"] == ["sporty"]
    assert r.json()["categories"] == []
    assert r.json()["budget_min"] is None
    assert r.json()["currency"] == "USD"


def test_preferences_remove_duplicates(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put(
        "/api/v1/preferences", json={"clothing_styles": ["casual", "casual", "formal"]}
    )
    assert r.json()["clothing_styles"] == ["casual", "formal"]


def test_invalid_preferences_are_rejected(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    bad = [
        {"clothing_styles": ["pirate"]},
        {"categories": ["hats"]},
        {"currency": "XYZ"},
        {"budget_min": -1},
        {"budget_min": 5000, "budget_max": 1000},
        {"budget_max": 10_000_001},
    ]
    for body in bad:
        r = ctx.client.put("/api/v1/preferences", json=body)
        assert r.status_code == 422, body


def test_equal_min_and_max_budget_is_allowed(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put("/api/v1/preferences", json={"budget_min": 1000, "budget_max": 1000})
    assert r.status_code == 200


def test_preferences_are_private_to_each_user(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/preferences").json()["clothing_styles"] == []


def test_delete_account_removes_measurements_and_preferences(ctx, monkeypatch):
    monkeypatch.setattr("app.services.accounts.delete_auth_user", lambda user_id, settings: None)
    setup_profile(ctx)
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)

    assert ctx.client.delete("/api/v1/me").status_code == 200
    assert ctx.client.get("/api/v1/measurements").json()["bmi"] is None
    assert ctx.client.get("/api/v1/preferences").json()["clothing_styles"] == []
    assert ctx.client.get("/api/v1/profile").status_code == 404
'@

W "backend\tests\test_db_integration.py" @'
import os

import pytest
from sqlalchemy import text

from app.core.config import get_settings
from app.db.session import get_engine


@pytest.mark.skipif(
    os.getenv("RUN_DB_TESTS") != "1",
    reason="set RUN_DB_TESTS=1 to run against the real database",
)
def test_tables_exist_with_row_level_security():
    url = get_settings().sqlalchemy_url
    assert url, "DATABASE_URL is not set"
    query = text(
        "select relname, relrowsecurity from pg_class "
        "where relname in ('profiles', 'consents', 'preferences') "
        "and relnamespace = 'public'::regnamespace"
    )
    with get_engine(url).connect() as conn:
        found = {row[0]: row[1] for row in conn.execute(query)}
    assert found == {"profiles": True, "consents": True, "preferences": True}


@pytest.mark.skipif(
    os.getenv("RUN_DB_TESTS") != "1",
    reason="set RUN_DB_TESTS=1 to run against the real database",
)
def test_profiles_has_measurement_columns():
    url = get_settings().sqlalchemy_url
    assert url, "DATABASE_URL is not set"
    query = text(
        "select column_name from information_schema.columns "
        "where table_schema = 'public' and table_name = 'profiles'"
    )
    with get_engine(url).connect() as conn:
        columns = {row[0] for row in conn.execute(query)}
    assert {"height_cm", "weight_kg"} <= columns
'@

W "documentation\ADR-0003-measurements-and-bmi.md" @'
# ADR-0003: Measurements, BMI and preferences

Status: accepted (Sprint 3)

BMI = weight (kg) / height (m)^2, rounded to one decimal. It is calculated whenever it is read and
never stored, so it can never be out of date. It is shown as a plain number with a note that it
is a general screening figure. We deliberately show no "underweight/overweight" labels: they add
little for styling and can hurt body image. BMI alone is never used for body shape or clothing
recommendations (project rule).

Units: metric only (cm, kg) in the MVP. Accepted ranges: height 100-250 cm, weight 20-300 kg
(wide on purpose; the avatar studio has its own narrower slider ranges). Users are 18+.

Storage: height and weight are two nullable columns on the profiles table. Style preferences,
preferred clothing categories and budget live in a separate preferences table. Both are covered
by the data-processing consent and by account deletion.

Separate endpoints (/measurements, /preferences) keep the Sprint 2 /profile contract unchanged.
'@

W "frontend\app\(app)\onboarding\page.tsx" @'
"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import MeasurementsForm from "@/components/auth/MeasurementsForm";
import PreferencesForm from "@/components/auth/PreferencesForm";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass } from "@/components/auth/styles";
import {
  type Me,
  getMe,
  recordConsent,
  saveMeasurements,
  savePreferences,
  saveProfile,
} from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";

type Step = "profile" | "measurements" | "preferences";

export default function OnboardingPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [step, setStep] = useState<Step>("profile");
  const token = session?.access_token;

  useEffect(() => {
    if (!token) return;
    getMe(token)
      .then((data) => {
        if (data.profile) router.replace("/profile");
        else setMe(data);
      })
      .catch((e) => setLoadError(errorMessage(e)));
  }, [token, router]);

  if (sessionError || loadError) {
    return (
      <Shell title="Set up your profile">
        <div className={errorClass}>{sessionError ?? loadError}</div>
      </Shell>
    );
  }
  if (loading || !me || !token) {
    return (
      <Shell title="Set up your profile">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  if (step === "measurements") {
    return (
      <Shell title="Step 2 of 3: Measurements">
        <p className="mb-4 text-sm text-white/60">
          Typed in by you, never scanned. You can skip this and add it later.
        </p>
        <MeasurementsForm
          submitLabel="Save and continue"
          onSkip={() => setStep("preferences")}
          onSubmit={async (value) => {
            await saveMeasurements(token, value);
            setStep("preferences");
          }}
        />
      </Shell>
    );
  }

  if (step === "preferences") {
    return (
      <Shell title="Step 3 of 3: Style preferences">
        <p className="mb-4 text-sm text-white/60">Optional. These help us suggest things you will like.</p>
        <PreferencesForm
          submitLabel="Finish"
          onSkip={() => router.push("/profile")}
          onSubmit={async (value) => {
            await savePreferences(token, value);
            router.push("/profile");
          }}
        />
      </Shell>
    );
  }

  return (
    <Shell title="Step 1 of 3: About you">
      <p className="mb-4 text-sm text-white/60">No photos or scans needed. We only ask for the basics.</p>
      <ProfileForm
        needsConsent={!me.data_processing_consent}
        submitLabel="Save and continue"
        onSubmit={async (value, consentGiven) => {
          if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
          await saveProfile(token, value);
          setStep("measurements");
        }}
      />
    </Shell>
  );
}
'@

W "frontend\app\(app)\profile\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { type ReactNode, useCallback, useEffect, useState } from "react";
import MeasurementsForm from "@/components/auth/MeasurementsForm";
import PreferencesForm from "@/components/auth/PreferencesForm";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import {
  type Me,
  getMe,
  recordConsent,
  saveMeasurements,
  savePreferences,
  saveProfile,
} from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";
import { GENDER_OPTIONS } from "@/lib/auth/validation";
import { BMI_NOTE } from "@/lib/health/measurements";
import { CATEGORY_OPTIONS, STYLE_OPTIONS, labelFor } from "@/lib/preferences/options";

type Section = "basics" | "measurements" | "preferences";

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="flex justify-between gap-4">
      <dt className="text-white/60">{label}</dt>
      <dd className="text-right">{children}</dd>
    </div>
  );
}

export default function ProfilePage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [editing, setEditing] = useState<Section | null>(null);
  const token = session?.access_token;

  const load = useCallback(async () => {
    if (!token) return;
    try {
      const data = await getMe(token);
      if (!data.profile) {
        router.replace("/onboarding");
        return;
      }
      setMe(data);
    } catch (e) {
      setLoadError(errorMessage(e));
    }
  }, [token, router]);

  useEffect(() => {
    void load();
  }, [load]);

  if (sessionError || loadError) {
    return (
      <Shell title="Your profile">
        <div className={errorClass}>{sessionError ?? loadError}</div>
      </Shell>
    );
  }
  if (loading || !me || !me.profile || !token) {
    return (
      <Shell title="Your profile">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  const profile = me.profile;
  const m = me.measurements;
  const prefs = me.preferences;
  const genderLabel = GENDER_OPTIONS.find((o) => o.value === profile.gender)?.label ?? "Not specified";
  const done = async () => {
    setEditing(null);
    await load();
  };

  if (editing === "basics") {
    return (
      <Shell title="Edit profile">
        <ProfileForm
          initial={profile}
          needsConsent={!me.data_processing_consent}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value, consentGiven) => {
            if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
            await saveProfile(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  if (editing === "measurements") {
    return (
      <Shell title="Edit measurements">
        <MeasurementsForm
          initial={m}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value) => {
            await saveMeasurements(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  if (editing === "preferences") {
    return (
      <Shell title="Edit style preferences">
        <PreferencesForm
          initial={prefs}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value) => {
            await savePreferences(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  const hasMeasurements = m.height_cm !== null && m.weight_kg !== null;
  const budget =
    prefs && (prefs.budget_min !== null || prefs.budget_max !== null)
      ? `${prefs.currency} ${prefs.budget_min ?? 0} - ${prefs.budget_max ?? "any"}`
      : "Not set";

  return (
    <Shell title="Your profile">
      <section>
        <dl className="space-y-3 text-sm">
          <Row label="Name">{profile.name}</Row>
          <Row label="Email">{me.email ?? "-"}</Row>
          <Row label="Age">{profile.age}</Row>
          <Row label="Gender">{genderLabel}</Row>
          <Row label="Country">{profile.country}</Row>
        </dl>
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("basics")}>Edit profile</button>
      </section>

      <section className="mt-6 border-t border-white/10 pt-6">
        <h2 className="mb-3 text-sm font-semibold">Measurements</h2>
        {hasMeasurements ? (
          <>
            <dl className="space-y-3 text-sm">
              <Row label="Height">{m.height_cm} cm</Row>
              <Row label="Weight">{m.weight_kg} kg</Row>
              <Row label="BMI">{m.bmi?.toFixed(1) ?? "-"}</Row>
            </dl>
            <p className="mt-2 text-xs text-white/50">{BMI_NOTE}</p>
          </>
        ) : (
          <p className="text-sm text-white/60">Not added yet.</p>
        )}
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("measurements")}>
          {hasMeasurements ? "Edit measurements" : "Add measurements"}
        </button>
      </section>

      <section className="mt-6 border-t border-white/10 pt-6">
        <h2 className="mb-3 text-sm font-semibold">Style preferences</h2>
        {prefs ? (
          <dl className="space-y-3 text-sm">
            <Row label="Styles">
              {prefs.clothing_styles.length ? prefs.clothing_styles.map((v) => labelFor(STYLE_OPTIONS, v)).join(", ") : "Not set"}
            </Row>
            <Row label="Shops for">
              {prefs.categories.length ? prefs.categories.map((v) => labelFor(CATEGORY_OPTIONS, v)).join(", ") : "Not set"}
            </Row>
            <Row label="Budget">{budget}</Row>
          </dl>
        ) : (
          <p className="text-sm text-white/60">Not added yet.</p>
        )}
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("preferences")}>
          {prefs ? "Edit preferences" : "Add preferences"}
        </button>
      </section>

      <div className="mt-8 space-y-3">
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}
'@

W "frontend\components\auth\MeasurementsForm.tsx" @'
"use client";

import { type FormEvent, useState } from "react";
import type { Measurements, MeasurementsInput } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import {
  BMI_NOTE,
  type MeasurementErrors,
  calculateBmi,
  parseMeasurements,
} from "@/lib/health/measurements";
import {
  buttonClass,
  errorClass,
  inputClass,
  labelClass,
  secondaryButtonClass,
} from "./styles";

interface Props {
  initial?: Measurements | null;
  submitLabel: string;
  onSubmit: (value: MeasurementsInput) => Promise<void>;
  onSkip?: () => void;
  onCancel?: () => void;
}

export default function MeasurementsForm({ initial, submitLabel, onSubmit, onSkip, onCancel }: Props) {
  const [height, setHeight] = useState(initial?.height_cm != null ? String(initial.height_cm) : "");
  const [weight, setWeight] = useState(initial?.weight_kg != null ? String(initial.weight_kg) : "");
  const [errors, setErrors] = useState<MeasurementErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const parsed = parseMeasurements({ height, weight });
  const bmi = parsed.ok ? calculateBmi(parsed.value.weight_kg, parsed.value.height_cm) : null;

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    const result = parseMeasurements({ height, weight });
    if (!result.ok) {
      setErrors(result.errors);
      return;
    }
    setErrors({});
    setBusy(true);
    try {
      await onSubmit(result.value);
    } catch (err) {
      setFormError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-4" noValidate>
      {formError && <div className={errorClass}>{formError}</div>}

      <div>
        <label className={labelClass} htmlFor="height">Height (cm)</label>
        <input id="height" inputMode="decimal" className={inputClass} value={height} onChange={(e) => setHeight(e.target.value)} />
        {errors.height && <p className="mt-1 text-xs text-red-300">{errors.height}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="weight">Weight (kg)</label>
        <input id="weight" inputMode="decimal" className={inputClass} value={weight} onChange={(e) => setWeight(e.target.value)} />
        {errors.weight && <p className="mt-1 text-xs text-red-300">{errors.weight}</p>}
      </div>

      {bmi !== null && (
        <div className="rounded-md bg-white/5 p-3 text-sm">
          BMI: <b>{bmi.toFixed(1)}</b>
          <p className="mt-1 text-xs text-white/50">{BMI_NOTE}</p>
        </div>
      )}

      <button type="submit" className={buttonClass} disabled={busy}>
        {busy ? "Saving..." : submitLabel}
      </button>
      {onSkip && (
        <button type="button" className={secondaryButtonClass} onClick={onSkip} disabled={busy}>
          Skip for now
        </button>
      )}
      {onCancel && (
        <button type="button" className={secondaryButtonClass} onClick={onCancel} disabled={busy}>
          Cancel
        </button>
      )}
    </form>
  );
}
'@

W "frontend\components\auth\PreferencesForm.tsx" @'
"use client";

import { type FormEvent, useState } from "react";
import type { Preferences, PreferencesInput } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import {
  CATEGORY_OPTIONS,
  CURRENCY_OPTIONS,
  type PreferencesErrors,
  STYLE_OPTIONS,
  parsePreferences,
} from "@/lib/preferences/options";
import {
  buttonClass,
  errorClass,
  inputClass,
  labelClass,
  secondaryButtonClass,
} from "./styles";

interface Props {
  initial?: Preferences | null;
  submitLabel: string;
  onSubmit: (value: PreferencesInput) => Promise<void>;
  onSkip?: () => void;
  onCancel?: () => void;
}

function toggle(list: string[], value: string): string[] {
  return list.includes(value) ? list.filter((v) => v !== value) : [...list, value];
}

function Chips({
  options,
  selected,
  onToggle,
}: {
  options: { value: string; label: string }[];
  selected: string[];
  onToggle: (value: string) => void;
}) {
  return (
    <div className="flex flex-wrap gap-2">
      {options.map((o) => {
        const on = selected.includes(o.value);
        return (
          <button
            key={o.value}
            type="button"
            aria-pressed={on}
            onClick={() => onToggle(o.value)}
            className={`rounded-full border px-3 py-1 text-xs ${
              on ? "border-white bg-white text-black" : "border-white/20 text-white/80"
            }`}
          >
            {o.label}
          </button>
        );
      })}
    </div>
  );
}

export default function PreferencesForm({ initial, submitLabel, onSubmit, onSkip, onCancel }: Props) {
  const [styles, setStyles] = useState<string[]>(initial?.clothing_styles ?? []);
  const [categories, setCategories] = useState<string[]>(initial?.categories ?? []);
  const [budgetMin, setBudgetMin] = useState(initial?.budget_min != null ? String(initial.budget_min) : "");
  const [budgetMax, setBudgetMax] = useState(initial?.budget_max != null ? String(initial.budget_max) : "");
  const [currency, setCurrency] = useState(initial?.currency ?? "INR");
  const [errors, setErrors] = useState<PreferencesErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    const result = parsePreferences({ styles, categories, budgetMin, budgetMax, currency });
    if (!result.ok) {
      setErrors(result.errors);
      return;
    }
    setErrors({});
    setBusy(true);
    try {
      await onSubmit(result.value);
    } catch (err) {
      setFormError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-5" noValidate>
      {formError && <div className={errorClass}>{formError}</div>}

      <div>
        <div className={labelClass}>Styles you like</div>
        <Chips options={STYLE_OPTIONS} selected={styles} onToggle={(v) => setStyles(toggle(styles, v))} />
      </div>

      <div>
        <div className={labelClass}>Clothing you shop for</div>
        <Chips options={CATEGORY_OPTIONS} selected={categories} onToggle={(v) => setCategories(toggle(categories, v))} />
      </div>

      <div>
        <div className={labelClass}>Shopping budget per item (optional)</div>
        <div className="flex gap-2">
          <select aria-label="Currency" className={`${inputClass} w-24`} value={currency} onChange={(e) => setCurrency(e.target.value)}>
            {CURRENCY_OPTIONS.map((c) => (
              <option key={c} value={c}>{c}</option>
            ))}
          </select>
          <input aria-label="Minimum budget" placeholder="Min" inputMode="numeric" className={inputClass} value={budgetMin} onChange={(e) => setBudgetMin(e.target.value)} />
          <input aria-label="Maximum budget" placeholder="Max" inputMode="numeric" className={inputClass} value={budgetMax} onChange={(e) => setBudgetMax(e.target.value)} />
        </div>
        {errors.budgetMin && <p className="mt-1 text-xs text-red-300">{errors.budgetMin}</p>}
        {errors.budgetMax && <p className="mt-1 text-xs text-red-300">{errors.budgetMax}</p>}
        {errors.currency && <p className="mt-1 text-xs text-red-300">{errors.currency}</p>}
      </div>

      <button type="submit" className={buttonClass} disabled={busy}>
        {busy ? "Saving..." : submitLabel}
      </button>
      {onSkip && (
        <button type="button" className={secondaryButtonClass} onClick={onSkip} disabled={busy}>
          Skip for now
        </button>
      )}
      {onCancel && (
        <button type="button" className={secondaryButtonClass} onClick={onCancel} disabled={busy}>
          Cancel
        </button>
      )}
    </form>
  );
}
'@

W "frontend\lib\api\account.test.ts" @'
import { afterEach, describe, expect, it, vi } from "vitest";
import {
  deleteAccount,
  getMe,
  recordConsent,
  saveMeasurements,
  savePreferences,
  saveProfile,
} from "./account";

afterEach(() => {
  vi.unstubAllGlobals();
});

function mockFetch(body: unknown, status = 200) {
  const fn = vi.fn().mockResolvedValue({
    ok: status >= 200 && status < 300,
    status,
    statusText: "x",
    json: async () => body,
  });
  vi.stubGlobal("fetch", fn);
  return fn;
}

describe("account api", () => {
  it("sends the bearer token when reading the current user", async () => {
    const fn = mockFetch({ id: "1", email: null, profile: null, data_processing_consent: false });
    await getMe("tok");
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/me");
    expect(init.headers.Authorization).toBe("Bearer tok");
  });

  it("saves the profile with PUT and a JSON body", async () => {
    const fn = mockFetch({});
    await saveProfile("tok", { name: "Asha", age: 25, gender: null, country: "India" });
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/profile");
    expect(init.method).toBe("PUT");
    expect(JSON.parse(init.body)).toEqual({ name: "Asha", age: 25, gender: null, country: "India" });
  });

  it("saves measurements with PUT", async () => {
    const fn = mockFetch({ height_cm: 172, weight_kg: 68, bmi: 23 });
    await saveMeasurements("tok", { height_cm: 172, weight_kg: 68 });
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/measurements");
    expect(init.method).toBe("PUT");
    expect(JSON.parse(init.body)).toEqual({ height_cm: 172, weight_kg: 68 });
  });

  it("saves preferences with PUT", async () => {
    const prefs = {
      clothing_styles: ["casual"],
      categories: ["jeans"],
      budget_min: null,
      budget_max: 2000,
      currency: "INR",
    };
    const fn = mockFetch(prefs);
    await savePreferences("tok", prefs);
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/preferences");
    expect(init.method).toBe("PUT");
    expect(JSON.parse(init.body)).toEqual(prefs);
  });

  it("records the data processing consent", async () => {
    const fn = mockFetch({});
    await recordConsent("tok", true);
    const body = JSON.parse(fn.mock.calls[0][1].body);
    expect(body).toEqual({ type: "data_processing", version: "1.0", granted: true });
  });

  it("deletes the account with DELETE", async () => {
    const fn = mockFetch({ status: "deleted" });
    await deleteAccount("tok");
    expect(fn.mock.calls[0][1].method).toBe("DELETE");
  });

  it("turns backend errors into ApiError", async () => {
    mockFetch(
      { error: { code: "consent_required", message: "need consent", details: null, request_id: "r" } },
      403,
    );
    await expect(
      saveProfile("tok", { name: "A", age: 20, gender: null, country: "IN" }),
    ).rejects.toMatchObject({ status: 403, code: "consent_required" });
  });
});
'@

W "frontend\lib\api\account.ts" @'
import { apiFetch } from "./client";

export type Gender = "female" | "male" | "other" | "prefer_not_to_say";

export interface Profile {
  user_id: string;
  name: string;
  age: number;
  gender: string | null;
  country: string;
}

export interface ProfileInput {
  name: string;
  age: number;
  gender: Gender | null;
  country: string;
}

export interface Measurements {
  height_cm: number | null;
  weight_kg: number | null;
  bmi: number | null;
}

export interface MeasurementsInput {
  height_cm: number;
  weight_kg: number;
}

export interface Preferences {
  clothing_styles: string[];
  categories: string[];
  budget_min: number | null;
  budget_max: number | null;
  currency: string;
}

export type PreferencesInput = Preferences;

export interface Me {
  id: string;
  email: string | null;
  profile: Profile | null;
  data_processing_consent: boolean;
  measurements: Measurements;
  preferences: Preferences | null;
}

export const CONSENT_VERSION = "1.0";

const authHeaders = (token: string) => ({ Authorization: `Bearer ${token}` });

export const getMe = (token: string) => apiFetch<Me>("/me", { headers: authHeaders(token) });

export const saveProfile = (token: string, body: ProfileInput) =>
  apiFetch<Profile>("/profile", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const saveMeasurements = (token: string, body: MeasurementsInput) =>
  apiFetch<Measurements>("/measurements", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const savePreferences = (token: string, body: PreferencesInput) =>
  apiFetch<Preferences>("/preferences", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const recordConsent = (token: string, granted: boolean) =>
  apiFetch<unknown>("/consents", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify({ type: "data_processing", version: CONSENT_VERSION, granted }),
  });

export const deleteAccount = (token: string) =>
  apiFetch<{ status: string }>("/me", { method: "DELETE", headers: authHeaders(token) });
'@

W "frontend\lib\health\measurements.test.ts" @'
import { describe, expect, it } from "vitest";
import { calculateBmi, parseMeasurements } from "./measurements";

describe("calculateBmi", () => {
  it("matches the backend for known values", () => {
    expect(calculateBmi(68, 172)).toBe(23.0);
    expect(calculateBmi(70, 175)).toBe(22.9);
    expect(calculateBmi(100, 180)).toBe(30.9);
  });

  it("returns null for missing or zero values", () => {
    expect(calculateBmi(0, 170)).toBeNull();
    expect(calculateBmi(70, 0)).toBeNull();
    expect(calculateBmi(Number.NaN, 170)).toBeNull();
  });
});

describe("parseMeasurements", () => {
  it("parses valid values and rounds to one decimal", () => {
    expect(parseMeasurements({ height: "172.46", weight: "68" })).toEqual({
      ok: true,
      value: { height_cm: 172.5, weight_kg: 68 },
    });
  });

  it("accepts a comma as the decimal mark", () => {
    const r = parseMeasurements({ height: "172,5", weight: "68,2" });
    expect(r.ok && r.value).toEqual({ height_cm: 172.5, weight_kg: 68.2 });
  });

  it("rejects empty, text and out-of-range values", () => {
    for (const values of [
      { height: "", weight: "68" },
      { height: "tall", weight: "68" },
      { height: "99", weight: "68" },
      { height: "251", weight: "68" },
      { height: "172", weight: "19" },
      { height: "172", weight: "301" },
    ]) {
      expect(parseMeasurements(values).ok).toBe(false);
    }
  });

  it("reports which field is wrong", () => {
    const r = parseMeasurements({ height: "172", weight: "5" });
    expect(r.ok).toBe(false);
    if (!r.ok) expect(Object.keys(r.errors)).toEqual(["weight"]);
  });
});
'@

W "frontend\lib\health\measurements.ts" @'
import type { MeasurementsInput } from "../api/account";

export const HEIGHT_RANGE = { min: 100, max: 250 };
export const WEIGHT_RANGE = { min: 20, max: 300 };

export const BMI_NOTE =
  "BMI is a general screening number. It does not describe your body shape, and we never use it " +
  "on its own for style advice.";

// BMI = weight (kg) / height (m)^2, one decimal. Same formula as the backend.
export function calculateBmi(weightKg: number, heightCm: number): number | null {
  if (!(weightKg > 0) || !(heightCm > 0)) return null;
  const metres = heightCm / 100;
  return Math.round((weightKg / (metres * metres)) * 10) / 10;
}

export interface MeasurementFormValues {
  height: string;
  weight: string;
}

export type MeasurementErrors = Partial<Record<keyof MeasurementFormValues, string>>;

export type MeasurementParse =
  | { ok: true; value: MeasurementsInput }
  | { ok: false; errors: MeasurementErrors };

function toNumber(text: string): number {
  const cleaned = text.trim().replace(",", ".");
  if (cleaned === "") return Number.NaN;
  return Number(cleaned);
}

const round1 = (n: number) => Math.round(n * 10) / 10;

export function parseMeasurements(values: MeasurementFormValues): MeasurementParse {
  const errors: MeasurementErrors = {};
  const height = toNumber(values.height);
  const weight = toNumber(values.weight);

  if (!Number.isFinite(height) || height < HEIGHT_RANGE.min || height > HEIGHT_RANGE.max) {
    errors.height = `Height must be between ${HEIGHT_RANGE.min} and ${HEIGHT_RANGE.max} cm.`;
  }
  if (!Number.isFinite(weight) || weight < WEIGHT_RANGE.min || weight > WEIGHT_RANGE.max) {
    errors.weight = `Weight must be between ${WEIGHT_RANGE.min} and ${WEIGHT_RANGE.max} kg.`;
  }
  if (Object.keys(errors).length > 0) return { ok: false, errors };
  return { ok: true, value: { height_cm: round1(height), weight_kg: round1(weight) } };
}
'@

W "frontend\lib\preferences\options.test.ts" @'
import { describe, expect, it } from "vitest";
import { parsePreferences } from "./options";

const base = {
  styles: ["formal", "casual"],
  categories: ["jeans"],
  budgetMin: "500",
  budgetMax: "3000",
  currency: "INR",
};

describe("parsePreferences", () => {
  it("parses valid values", () => {
    const r = parsePreferences(base);
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.value.clothing_styles).toEqual(["casual", "formal"]);
      expect(r.value.categories).toEqual(["jeans"]);
      expect(r.value.budget_min).toBe(500);
      expect(r.value.budget_max).toBe(3000);
    }
  });

  it("treats empty budget fields as not set", () => {
    const r = parsePreferences({ ...base, budgetMin: "", budgetMax: "" });
    expect(r.ok && r.value.budget_min).toBeNull();
    expect(r.ok && r.value.budget_max).toBeNull();
  });

  it("rejects negative, decimal or text budgets", () => {
    for (const v of ["-1", "10.5", "abc"]) {
      expect(parsePreferences({ ...base, budgetMin: v }).ok).toBe(false);
    }
  });

  it("rejects a maximum below the minimum but allows equal values", () => {
    expect(parsePreferences({ ...base, budgetMin: "5000", budgetMax: "1000" }).ok).toBe(false);
    expect(parsePreferences({ ...base, budgetMin: "1000", budgetMax: "1000" }).ok).toBe(true);
  });

  it("rejects an unknown currency and drops unknown styles", () => {
    expect(parsePreferences({ ...base, currency: "XYZ" }).ok).toBe(false);
    const r = parsePreferences({ ...base, styles: ["casual", "pirate"] });
    expect(r.ok && r.value.clothing_styles).toEqual(["casual"]);
  });
});
'@

W "frontend\lib\preferences\options.ts" @'
import type { PreferencesInput } from "../api/account";

export const STYLE_OPTIONS = [
  { value: "casual", label: "Casual" },
  { value: "smart_casual", label: "Smart casual" },
  { value: "formal", label: "Formal" },
  { value: "streetwear", label: "Streetwear" },
  { value: "ethnic", label: "Ethnic" },
  { value: "sporty", label: "Sporty" },
  { value: "minimalist", label: "Minimalist" },
  { value: "party", label: "Party" },
];

export const CATEGORY_OPTIONS = [
  { value: "shirts", label: "Shirts" },
  { value: "t_shirts", label: "T-shirts" },
  { value: "trousers", label: "Trousers" },
  { value: "jeans", label: "Jeans" },
  { value: "jackets", label: "Jackets" },
  { value: "dresses", label: "Dresses" },
  { value: "ethnic_wear", label: "Ethnic wear" },
  { value: "western_wear", label: "Western wear" },
  { value: "footwear", label: "Footwear" },
  { value: "accessories", label: "Accessories" },
];

export const CURRENCY_OPTIONS = ["INR", "USD", "EUR", "GBP"];

export const MAX_BUDGET = 10_000_000;

export function labelFor(options: { value: string; label: string }[], value: string): string {
  return options.find((o) => o.value === value)?.label ?? value;
}

export interface PreferencesFormValues {
  styles: string[];
  categories: string[];
  budgetMin: string;
  budgetMax: string;
  currency: string;
}

export type PreferencesErrors = Partial<Record<"budgetMin" | "budgetMax" | "currency", string>>;

export type PreferencesParse =
  | { ok: true; value: PreferencesInput }
  | { ok: false; errors: PreferencesErrors };

function parseBudget(text: string): number | null | "invalid" {
  const trimmed = text.trim();
  if (trimmed === "") return null;
  const n = Number(trimmed);
  if (!Number.isInteger(n) || n < 0 || n > MAX_BUDGET) return "invalid";
  return n;
}

export function parsePreferences(values: PreferencesFormValues): PreferencesParse {
  const errors: PreferencesErrors = {};
  const min = parseBudget(values.budgetMin);
  const max = parseBudget(values.budgetMax);

  if (min === "invalid") errors.budgetMin = "Enter a whole number, 0 or more.";
  if (max === "invalid") errors.budgetMax = "Enter a whole number, 0 or more.";
  if (typeof min === "number" && typeof max === "number" && max < min) {
    errors.budgetMax = "Maximum must be at least the minimum.";
  }
  if (!CURRENCY_OPTIONS.includes(values.currency)) errors.currency = "Choose a currency.";

  if (Object.keys(errors).length > 0) return { ok: false, errors };

  const known = (options: { value: string }[], picked: string[]) =>
    options.map((o) => o.value).filter((v) => picked.includes(v));

  return {
    ok: true,
    value: {
      clothing_styles: known(STYLE_OPTIONS, values.styles),
      categories: known(CATEGORY_OPTIONS, values.categories),
      budget_min: min as number | null,
      budget_max: max as number | null,
      currency: values.currency,
    },
  };
}
'@

Push-Location (Join-Path $root "backend")
Write-Host "[2/5] Updating database tables (alembic upgrade head)..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m alembic upgrade head
$migrationOk = ($LASTEXITCODE -eq 0)

Write-Host "[3/5] Running backend tests..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m pytest
$backendOk = ($LASTEXITCODE -eq 0)

$dbOk = $false
if ($migrationOk) {
  Write-Host "[4/5] Checking tables, columns and row-level security in the real database..." -ForegroundColor Cyan
  $env:RUN_DB_TESTS = "1"
  & .\.venv\Scripts\python.exe -m pytest tests/test_db_integration.py
  $dbOk = ($LASTEXITCODE -eq 0)
  Remove-Item Env:RUN_DB_TESTS -ErrorAction SilentlyContinue
}
Pop-Location

Write-Host "[5/5] Running frontend tests..." -ForegroundColor Cyan
Push-Location (Join-Path $root "frontend")
& npm.cmd test
$frontendOk = ($LASTEXITCODE -eq 0)
Pop-Location

function Show($label, $ok) { Write-Host ($label + ": " + $(if ($ok) { "PASSED" } else { "FAILED" })) }
Write-Host ""
Write-Host "================ RESULT ================" -ForegroundColor Cyan
Show "Database migration        " $migrationOk
Show "Tables/columns/RLS in DB   " $dbOk
Show "Backend tests              " $backendOk
Show "Frontend tests             " $frontendOk
Write-Host ""
Write-Host "NEXT STEPS" -ForegroundColor Yellow
Write-Host "1. Restart the backend (Ctrl+C, then: cd backend ; uvicorn app.main:app --reload)."
Write-Host "2. Frontend: cd frontend ; npm run dev   (restart it if it was running)."
Write-Host "3. Open http://localhost:3000/profile and try 'Add measurements' and 'Add preferences'."
Write-Host "4. Then: git add . ; git commit -m 'feat: sprint 3 measurements, BMI and preferences' ; git push"
