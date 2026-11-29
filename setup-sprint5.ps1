# =====================================================================
# setup-sprint5.ps1
# Sprint 5: saving and editing avatars, and the digital twin dashboard.
# Adds a database migration (alembic upgrade head runs against your Supabase database: two new
# tables, avatars and avatar_versions). No new libraries are needed.
#
# HOW TO RUN (PowerShell, from the project root = folder containing backend and frontend):
#   powershell -ExecutionPolicy Bypass -File .\setup-sprint5.ps1
# Safe to run again: files are overwritten.
# =====================================================================
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root "backend")) -or -not (Test-Path (Join-Path $root "frontend"))) {
  throw "Run this from the project root (the folder that contains backend and frontend)."
}
if (-not (Test-Path (Join-Path $root "backend\alembic\versions\0002_measurements_and_preferences.py"))) {
  throw "Sprint 3 files not found. Run setup-sprint3.ps1 first."
}
if (-not (Test-Path (Join-Path $root "frontend\lib\avatar\headGeometry.ts"))) {
  throw "Sprint 4 files not found. Run setup-sprint4.ps1 first."
}
Write-Host "Project root: $root" -ForegroundColor Cyan

function W($p, $c) {
  $full = Join-Path $root $p
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding $false))
}

Write-Host "[1/6] Writing project files..." -ForegroundColor Cyan
W "README.md" @'
# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (done)
- Sprint 2: registration, login, consent, profile, account deletion (done)
- Sprint 3: measurements, BMI, style preferences and budget (done)
- Sprint 4: avatar studio with face, body, hair and facial hair customisation (done)
- Sprint 5: saving and editing avatars, digital twin dashboard (this sprint)
- Planned, not implemented: recommendations, skincare, try-on, shopping

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m alembic upgrade head
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.
'@

W "backend\alembic\versions\0003_avatars.py" @'
"""avatars and avatar versions

Revision ID: 0003
Revises: 0002
Create Date: 2026-11-30
"""
import sqlalchemy as sa
from alembic import op

revision = "0003"
down_revision = "0002"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "avatars",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("name", sa.String(60), nullable=False),
        sa.Column("params", sa.JSON(), nullable=False),
        sa.Column("schema_version", sa.Integer(), nullable=False, server_default="2"),
        sa.Column("is_active", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
    )
    op.create_index("ix_avatars_user_id", "avatars", ["user_id"])
    op.create_index(
        "uq_avatars_one_active",
        "avatars",
        ["user_id"],
        unique=True,
        postgresql_where=sa.text("is_active"),
    )

    op.create_table(
        "avatar_versions",
        sa.Column("id", sa.Uuid(), primary_key=True, server_default=sa.text("gen_random_uuid()")),
        sa.Column("avatar_id", sa.Uuid(), nullable=False),
        sa.Column("params", sa.JSON(), nullable=False),
        sa.Column("schema_version", sa.Integer(), nullable=False, server_default="2"),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["avatar_id"], ["avatars.id"], ondelete="CASCADE"),
    )
    op.create_index("ix_avatar_versions_avatar_id", "avatar_versions", ["avatar_id"])

    op.execute("ALTER TABLE avatars ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE avatar_versions ENABLE ROW LEVEL SECURITY")


def downgrade() -> None:
    op.drop_index("ix_avatar_versions_avatar_id", table_name="avatar_versions")
    op.drop_table("avatar_versions")
    op.drop_index("uq_avatars_one_active", table_name="avatars")
    op.drop_index("ix_avatars_user_id", table_name="avatars")
    op.drop_table("avatars")
'@

W "backend\app\api\v1\avatars.py" @'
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
'@

W "backend\app\api\v1\router.py" @'
from fastapi import APIRouter

from app.api.v1 import avatars, consents, health, me, measurements, preferences, profile

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(profile.router)
api_router.include_router(consents.router)
api_router.include_router(measurements.router)
api_router.include_router(preferences.router)
api_router.include_router(avatars.router)
'@

W "backend\app\models\__init__.py" @'
"""Database models. Import them here so Base.metadata knows every table."""
from app.models.avatar import Avatar, AvatarVersion
from app.models.consent import Consent
from app.models.preferences import Preferences
from app.models.profile import Profile

__all__ = ["Avatar", "AvatarVersion", "Consent", "Preferences", "Profile"]
'@

W "backend\app\models\avatar.py" @'
import uuid
from datetime import datetime, timezone
from typing import Any

from sqlalchemy import JSON, Boolean, DateTime, Index, Integer, String, Uuid, func, text
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


def _now() -> datetime:
    return datetime.now(timezone.utc)


class Avatar(Base):
    """A saved digital twin: a name plus the avatar numbers (JSON). user_id = auth.users.id."""

    __tablename__ = "avatars"
    __table_args__ = (
        # at most one active avatar per person, enforced by the database
        Index(
            "uq_avatars_one_active",
            "user_id",
            unique=True,
            postgresql_where=text("is_active"),
            sqlite_where=text("is_active"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, index=True)
    name: Mapped[str] = mapped_column(String(60))
    params: Mapped[dict[str, Any]] = mapped_column(JSON)
    schema_version: Mapped[int] = mapped_column(Integer, default=2)
    is_active: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_now, server_default=func.now()
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_now, onupdate=_now, server_default=func.now()
    )


class AvatarVersion(Base):
    """Snapshot of an avatar's numbers from before a change."""

    __tablename__ = "avatar_versions"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    avatar_id: Mapped[uuid.UUID] = mapped_column(Uuid, index=True)
    params: Mapped[dict[str, Any]] = mapped_column(JSON)
    schema_version: Mapped[int] = mapped_column(Integer, default=2)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_now, server_default=func.now()
    )
'@

W "backend\app\repositories\avatars.py" @'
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
'@

W "backend\app\schemas\avatar.py" @'
import uuid
from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

BodyShape = Literal[
    "custom", "rectangle", "hourglass", "pear", "apple", "inverted_triangle", "athletic"
]
FaceShape = Literal["custom", "oval", "round", "square", "heart", "long"]
EyeShape = Literal["round", "almond", "narrow"]
BrowShape = Literal["straight", "soft_arch", "angled"]
NoseShape = Literal["straight", "rounded", "pointed"]
LipShape = Literal["balanced", "full", "thin"]
HairStyle = Literal["bald", "buzz", "short", "medium", "long"]
FacialHair = Literal["none", "stubble", "moustache", "goatee", "beard"]

HEX_COLOR = r"^#[0-9a-fA-F]{6}$"
STRICT = ConfigDict(extra="forbid")


# The same fields, ranges and names as the studio (frontend/lib/avatar/params.ts).
class AvatarBody(BaseModel):
    model_config = STRICT

    height_cm: float = Field(ge=140, le=210)
    weight_kg: float = Field(ge=35, le=160)
    shoulder_cm: float = Field(ge=34, le=60)
    chest_cm: float = Field(ge=70, le=140)
    waist_cm: float = Field(ge=55, le=130)
    hip_cm: float = Field(ge=70, le=145)
    arm_ratio: float = Field(ge=0, le=1)
    leg_ratio: float = Field(ge=0, le=1)
    torso_ratio: float = Field(ge=0, le=1)
    body_shape: BodyShape


class AvatarFace(BaseModel):
    model_config = STRICT

    face_shape: FaceShape
    face_width: float = Field(ge=0, le=1)
    face_length: float = Field(ge=0, le=1)
    forehead: float = Field(ge=0, le=1)
    jaw: float = Field(ge=0, le=1)
    chin: float = Field(ge=0, le=1)
    eye_shape: EyeShape
    eye_size: float = Field(ge=0, le=1)
    eye_spacing: float = Field(ge=0, le=1)
    eyebrow_shape: BrowShape
    nose_shape: NoseShape
    nose_width: float = Field(ge=0, le=1)
    lip_shape: LipShape
    lip_size: float = Field(ge=0, le=1)


class AvatarAppearance(BaseModel):
    model_config = STRICT

    skin_tone: str = Field(pattern=HEX_COLOR)
    hair_style: HairStyle
    hair_length: float = Field(ge=0, le=1)
    hair_color: str = Field(pattern=HEX_COLOR)
    facial_hair: FacialHair


class AvatarParams(BaseModel):
    model_config = STRICT

    schema_version: Literal[2]
    body: AvatarBody
    face: AvatarFace
    appearance: AvatarAppearance


class AvatarCreate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str = Field(min_length=1, max_length=60)
    params: AvatarParams
    make_active: bool = True


class AvatarUpdate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    name: str | None = Field(default=None, min_length=1, max_length=60)
    params: AvatarParams | None = None

    @model_validator(mode="after")
    def needs_a_change(self):
        if self.name is None and self.params is None:
            raise ValueError("Provide a name or params to update")
        return self


class AvatarOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    name: str
    is_active: bool
    params: dict[str, Any]
    schema_version: int
    created_at: datetime
    updated_at: datetime


class AvatarVersionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    schema_version: int
    created_at: datetime
'@

W "backend\app\services\accounts.py" @'
import logging
import uuid

import httpx
from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.config import Settings
from app.core.errors import AppError
from app.repositories import avatars as avatars_repo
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
    avatars_repo.delete_all_for_user(db, user.id)
    preferences_repo.delete_preferences(db, user.id)
    profiles.delete_profile(db, user.id)
    consents.delete_all_consents(db, user.id)
'@

W "backend\app\services\avatars.py" @'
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
'@

W "backend\tests\conftest.py" @'
import types
import uuid

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

import app.models  # noqa: F401
from app.core.auth import AuthUser, get_current_user
from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.db.base import Base
from app.db.session import get_db
from app.main import create_app

USER_A = AuthUser(id=uuid.UUID("11111111-1111-1111-1111-111111111111"), email="a@example.com")
USER_B = AuthUser(id=uuid.UUID("22222222-2222-2222-2222-222222222222"), email="b@example.com")

VALID_PROFILE = {"name": "Asha", "age": 25, "gender": "female", "country": "India"}
CONSENT = {"type": "data_processing", "version": "1.0", "granted": True}


def make_settings(**overrides) -> Settings:
    values = dict(
        database_url=None,
        supabase_url="https://example.supabase.co",
        supabase_anon_key="anon",
        supabase_service_role_key="service",
    )
    values.update(overrides)
    return Settings(_env_file=None, **values)


def build_context(authenticated: bool):
    """A test app backed by in-memory SQLite. With authenticated=True the token check is
    replaced by a switchable fake user; otherwise the real token check runs."""
    engine = create_engine(
        "sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool
    )
    Base.metadata.create_all(engine)
    session_factory = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)
    settings = make_settings()
    app = create_app(settings)
    current = {"user": USER_A}

    def override_db():
        db = session_factory()
        try:
            yield db
        finally:
            db.close()

    def override_user():
        if current["user"] is None:
            raise AppError("not_authenticated", "Authentication required", 401)
        return current["user"]

    app.dependency_overrides[get_db] = override_db
    app.dependency_overrides[get_settings] = lambda: settings
    if authenticated:
        app.dependency_overrides[get_current_user] = override_user

    return types.SimpleNamespace(
        app=app,
        session=session_factory,
        client=TestClient(app),
        login=lambda user: current.__setitem__("user", user),
    )


@pytest.fixture
def ctx():
    return build_context(authenticated=True)


@pytest.fixture
def raw():
    return build_context(authenticated=False)
'@

W "backend\tests\test_avatars_api.py" @'
import copy

from sqlalchemy import func, select

from app.models.avatar import Avatar, AvatarVersion
from tests.conftest import CONSENT, USER_B, VALID_PROFILE

BASE_PARAMS = {
    "schema_version": 2,
    "body": {
        "height_cm": 172,
        "weight_kg": 68,
        "shoulder_cm": 44,
        "chest_cm": 94,
        "waist_cm": 80,
        "hip_cm": 96,
        "arm_ratio": 0.5,
        "leg_ratio": 0.5,
        "torso_ratio": 0.5,
        "body_shape": "custom",
    },
    "face": {
        "face_shape": "custom",
        "face_width": 0.5,
        "face_length": 0.5,
        "forehead": 0.5,
        "jaw": 0.5,
        "chin": 0.5,
        "eye_shape": "round",
        "eye_size": 0.5,
        "eye_spacing": 0.5,
        "eyebrow_shape": "straight",
        "nose_shape": "straight",
        "nose_width": 0.5,
        "lip_shape": "balanced",
        "lip_size": 0.5,
    },
    "appearance": {
        "skin_tone": "#C68642",
        "hair_style": "short",
        "hair_length": 0.5,
        "hair_color": "#2B1B12",
        "facial_hair": "none",
    },
}


def params(**body):
    p = copy.deepcopy(BASE_PARAMS)
    p["body"].update(body)
    return p


def consent(ctx, granted=True):
    ctx.client.post("/api/v1/consents", json=dict(CONSENT, granted=granted))


def create(ctx, name="My twin", make_active=None, **body):
    payload = {"name": name, "params": params(**body)}
    if make_active is not None:
        payload["make_active"] = make_active
    return ctx.client.post("/api/v1/avatars", json=payload)


def avatars(ctx):
    return ctx.client.get("/api/v1/avatars").json()


# ---------------- create and read ----------------


def test_list_is_empty_at_first(ctx):
    assert avatars(ctx) == []


def test_saving_needs_consent(ctx):
    r = create(ctx)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_first_avatar_is_active_and_roundtrips(ctx):
    consent(ctx)
    r = create(ctx, name="  My twin  ")
    assert r.status_code == 201
    body = r.json()
    assert body["name"] == "My twin"
    assert body["is_active"] is True
    assert body["params"] == params()
    got = ctx.client.get(f"/api/v1/avatars/{body['id']}")
    assert got.status_code == 200
    assert got.json()["params"] == params()


def test_new_avatar_becomes_active_by_default(ctx):
    consent(ctx)
    first = create(ctx, name="A").json()
    second = create(ctx, name="B").json()
    by_id = {a["id"]: a for a in avatars(ctx)}
    assert by_id[first["id"]]["is_active"] is False
    assert by_id[second["id"]]["is_active"] is True


def test_new_avatar_can_stay_inactive(ctx):
    consent(ctx)
    first = create(ctx, name="A").json()
    second = create(ctx, name="B", make_active=False).json()
    by_id = {a["id"]: a for a in avatars(ctx)}
    assert by_id[first["id"]]["is_active"] is True
    assert by_id[second["id"]]["is_active"] is False


def test_active_avatar_is_listed_first(ctx):
    consent(ctx)
    create(ctx, name="A")
    create(ctx, name="B", make_active=False)
    assert avatars(ctx)[0]["is_active"] is True


def test_at_most_ten_avatars(ctx):
    consent(ctx)
    for i in range(10):
        assert create(ctx, name=f"A{i}").status_code == 201
    r = create(ctx, name="one too many")
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "avatar_limit_reached"
    assert len(avatars(ctx)) == 10


# ---------------- validation ----------------


def test_invalid_avatars_are_rejected(ctx):
    consent(ctx)
    good = params()

    def bad(mutate):
        p = copy.deepcopy(good)
        mutate(p)
        return ctx.client.post("/api/v1/avatars", json={"name": "x", "params": p})

    cases = {
        "old schema version": lambda p: p.update(schema_version=1),
        "unknown top-level field": lambda p: p.update(extra="x"),
        "unknown body field": lambda p: p["body"].update(wings=2),
        "height too tall": lambda p: p["body"].update(height_cm=300),
        "height too short": lambda p: p["body"].update(height_cm=100),
        "negative ratio": lambda p: p["body"].update(arm_ratio=-0.1),
        "unknown body shape": lambda p: p["body"].update(body_shape="banana"),
        "unknown face shape": lambda p: p["face"].update(face_shape="banana"),
        "face slider above 1": lambda p: p["face"].update(jaw=1.5),
        "bad skin colour": lambda p: p["appearance"].update(skin_tone="red"),
        "bad hair colour": lambda p: p["appearance"].update(hair_color="#12345"),
        "unknown hair style": lambda p: p["appearance"].update(hair_style="mohawk"),
        "missing body": lambda p: p.pop("body"),
        "missing face field": lambda p: p["face"].pop("chin"),
    }
    for label, mutate in cases.items():
        r = bad(mutate)
        assert r.status_code == 422, label
        assert r.json()["error"]["code"] == "validation_error", label
    assert avatars(ctx) == []


def test_name_rules(ctx):
    consent(ctx)
    for name in ["", "   ", "x" * 61]:
        r = ctx.client.post("/api/v1/avatars", json={"name": name, "params": params()})
        assert r.status_code == 422, repr(name)
    assert ctx.client.post("/api/v1/avatars", json={"name": "x" * 60, "params": params()}).status_code == 201


def test_unknown_and_malformed_ids(ctx):
    consent(ctx)
    missing = "00000000-0000-0000-0000-000000000000"
    assert ctx.client.get(f"/api/v1/avatars/{missing}").status_code == 404
    assert ctx.client.get(f"/api/v1/avatars/{missing}").json()["error"]["code"] == "avatar_not_found"
    assert ctx.client.get("/api/v1/avatars/not-a-uuid").status_code == 422


# ---------------- update and history ----------------


def test_name_only_update_keeps_numbers_and_adds_no_version(ctx):
    consent(ctx)
    a = create(ctx).json()
    r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"name": "Renamed"})
    assert r.status_code == 200
    assert r.json()["name"] == "Renamed"
    assert r.json()["params"] == params()
    assert ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json() == []


def test_update_with_empty_body_is_rejected(ctx):
    consent(ctx)
    a = create(ctx).json()
    assert ctx.client.put(f"/api/v1/avatars/{a['id']}", json={}).status_code == 422
    assert ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"name": None}).status_code == 422


def test_changing_numbers_keeps_the_previous_version(ctx):
    consent(ctx)
    a = create(ctx, height_cm=172).json()
    r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=180)})
    assert r.status_code == 200
    assert r.json()["params"]["body"]["height_cm"] == 180

    versions = ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json()
    assert len(versions) == 1
    with ctx.session() as db:
        stored = db.scalars(select(AvatarVersion)).one()
        assert stored.params["body"]["height_cm"] == 172


def test_saving_identical_numbers_adds_no_version(ctx):
    consent(ctx)
    a = create(ctx).json()
    ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params()})
    assert ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json() == []


def test_only_the_newest_twenty_versions_are_kept(ctx):
    consent(ctx)
    a = create(ctx).json()
    for i in range(25):
        r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=150 + i)})
        assert r.status_code == 200
    assert len(ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json()) == 20


def test_updating_needs_consent(ctx):
    consent(ctx)
    a = create(ctx).json()
    consent(ctx, granted=False)
    r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"name": "New"})
    assert r.status_code == 403


# ---------------- activate and delete ----------------


def test_activating_switches_the_active_avatar(ctx):
    consent(ctx)
    a = create(ctx, name="A").json()
    b = create(ctx, name="B").json()
    r = ctx.client.post(f"/api/v1/avatars/{a['id']}/activate")
    assert r.status_code == 200
    assert r.json()["is_active"] is True
    active = [x["id"] for x in avatars(ctx) if x["is_active"]]
    assert active == [a["id"]]
    assert b["id"] not in active


def test_activating_an_active_avatar_changes_nothing(ctx):
    consent(ctx)
    a = create(ctx).json()
    assert ctx.client.post(f"/api/v1/avatars/{a['id']}/activate").status_code == 200
    assert [x["id"] for x in avatars(ctx) if x["is_active"]] == [a["id"]]


def test_deleting_the_active_avatar_activates_another(ctx):
    consent(ctx)
    a = create(ctx, name="A").json()
    create(ctx, name="B")
    create(ctx, name="C")
    ctx.client.post(f"/api/v1/avatars/{a['id']}/activate")
    assert ctx.client.delete(f"/api/v1/avatars/{a['id']}").status_code == 200
    remaining = avatars(ctx)
    assert len(remaining) == 2
    assert a["id"] not in [x["id"] for x in remaining]
    assert len([x for x in remaining if x["is_active"]]) == 1


def test_deleting_an_inactive_avatar_keeps_the_active_one(ctx):
    consent(ctx)
    a = create(ctx, name="A").json()
    b = create(ctx, name="B", make_active=False).json()
    assert ctx.client.delete(f"/api/v1/avatars/{b['id']}").status_code == 200
    remaining = avatars(ctx)
    assert [x["id"] for x in remaining] == [a["id"]]
    assert remaining[0]["is_active"] is True


def test_deleting_the_last_avatar_leaves_none(ctx):
    consent(ctx)
    a = create(ctx).json()
    assert ctx.client.delete(f"/api/v1/avatars/{a['id']}").status_code == 200
    assert avatars(ctx) == []


def test_deleting_removes_history_and_works_without_consent(ctx):
    consent(ctx)
    a = create(ctx).json()
    ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=190)})
    consent(ctx, granted=False)
    assert ctx.client.delete(f"/api/v1/avatars/{a['id']}").status_code == 200
    with ctx.session() as db:
        assert db.scalar(select(func.count()).select_from(AvatarVersion)) == 0
        assert db.scalar(select(func.count()).select_from(Avatar)) == 0


# ---------------- privacy ----------------


def test_nobody_can_reach_another_persons_avatars(ctx):
    consent(ctx)
    a = create(ctx).json()

    ctx.login(USER_B)
    consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    assert avatars(ctx) == []
    url = f"/api/v1/avatars/{a['id']}"
    assert ctx.client.get(url).status_code == 404
    assert ctx.client.put(url, json={"name": "Hacked"}).status_code == 404
    assert ctx.client.post(f"{url}/activate").status_code == 404
    assert ctx.client.delete(url).status_code == 404
    assert ctx.client.get(f"{url}/versions").status_code == 404

    ctx.login(None)
    assert ctx.client.get("/api/v1/avatars").status_code == 401


def test_each_person_has_their_own_active_avatar(ctx):
    consent(ctx)
    create(ctx, name="A's twin")
    ctx.login(USER_B)
    consent(ctx)
    b = create(ctx, name="B's twin").json()
    assert b["is_active"] is True


def test_deleting_the_account_removes_avatars_and_history(ctx, monkeypatch):
    monkeypatch.setattr("app.services.accounts.delete_auth_user", lambda user_id, settings: None)
    consent(ctx)
    a = create(ctx).json()
    ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=190)})

    assert ctx.client.delete("/api/v1/me").status_code == 200
    assert avatars(ctx) == []
    with ctx.session() as db:
        assert db.scalar(select(func.count()).select_from(AvatarVersion)) == 0
        assert db.scalar(select(func.count()).select_from(Avatar)) == 0
'@

W "backend\tests\test_db_integration.py" @'
import os

import pytest
from sqlalchemy import text

from app.core.config import get_settings
from app.db.session import get_engine

needs_db = pytest.mark.skipif(
    os.getenv("RUN_DB_TESTS") != "1",
    reason="set RUN_DB_TESTS=1 to run against the real database",
)


def _query(sql: str):
    url = get_settings().sqlalchemy_url
    assert url, "DATABASE_URL is not set"
    with get_engine(url).connect() as conn:
        return list(conn.execute(text(sql)))


@needs_db
def test_tables_exist_with_row_level_security():
    rows = _query(
        "select relname, relrowsecurity from pg_class "
        "where relname in ('profiles', 'consents', 'preferences', 'avatars', 'avatar_versions') "
        "and relnamespace = 'public'::regnamespace"
    )
    found = {row[0]: row[1] for row in rows}
    assert found == {
        "profiles": True,
        "consents": True,
        "preferences": True,
        "avatars": True,
        "avatar_versions": True,
    }


@needs_db
def test_profiles_has_measurement_columns():
    rows = _query(
        "select column_name from information_schema.columns "
        "where table_schema = 'public' and table_name = 'profiles'"
    )
    assert {"height_cm", "weight_kg"} <= {row[0] for row in rows}


@needs_db
def test_database_allows_only_one_active_avatar_per_person():
    rows = _query(
        "select indexdef from pg_indexes "
        "where schemaname = 'public' and indexname = 'uq_avatars_one_active'"
    )
    assert rows, "partial unique index is missing"
    definition = rows[0][0].upper()
    assert "UNIQUE" in definition and "WHERE" in definition
'@

W "documentation\ADR-0005-avatar-storage.md" @'
# ADR-0005: Saving avatars

Status: accepted (Sprint 5)

Storage: an avatar is stored as a small JSON document of numbers and option names (schema_version 2)
in the avatars table, plus a name. No 3D models or images are stored.

The server checks every saved avatar against the same ranges and allowed names the studio uses and
rejects anything else, so bad or oversized data cannot be stored. Unknown fields are refused.

Limits: up to 10 avatars per person. Exactly one is "active" (the one the studio opens by default);
the database enforces this with a partial unique index.

History: when an avatar's numbers change, the previous version is kept in avatar_versions (the
newest 20 per avatar). Name-only changes and saves with identical numbers add nothing. There is no
screen for history yet; the data is kept so one can be added.

Privacy: all queries filter by the signed-in person's id. Another person's avatar answers "not
found", not "forbidden", so its existence is not revealed. Saving needs the data-processing consent;
reading and deleting do not. Account deletion removes avatars and their history. Row-level security
is on with no policies, as for the other tables.

Unsaved work: the studio warns before the tab is closed with unsaved changes. It cannot stop in-app
navigation yet.
'@

W "frontend\app\(app)\dashboard\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import { getMe } from "@/lib/api/account";
import { type AvatarRecord, activateAvatar, deleteAvatar, listAvatars } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { summarizeAvatar } from "@/lib/avatar/summary";
import { useRequireSession } from "@/lib/auth/useSession";

const MAX_AVATARS = 10;

export default function DashboardPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const token = session?.access_token;
  const [name, setName] = useState<string | null>(null);
  const [avatars, setAvatars] = useState<AvatarRecord[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    if (!token) return;
    try {
      const [me, list] = await Promise.all([getMe(token), listAvatars(token)]);
      if (!me.profile) {
        router.replace("/onboarding");
        return;
      }
      setName(me.profile.name);
      setAvatars(list);
      setError(null);
    } catch (e) {
      setError(errorMessage(e));
    }
  }, [token, router]);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  async function makeActive(avatar: AvatarRecord) {
    if (!token) return;
    setBusyId(avatar.id);
    try {
      await activateAvatar(token, avatar.id);
      await refresh();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusyId(null);
    }
  }

  async function remove(avatar: AvatarRecord) {
    if (!token) return;
    if (!window.confirm(`Delete "${avatar.name}"? This cannot be undone.`)) return;
    setBusyId(avatar.id);
    try {
      await deleteAvatar(token, avatar.id);
      await refresh();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusyId(null);
    }
  }

  if (sessionError) {
    return (
      <Shell title="Your digital twin">
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session || (avatars === null && !error)) {
    return (
      <Shell title="Your digital twin">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  const count = avatars?.length ?? 0;

  return (
    <Shell title={name ? `Hi ${name}, this is your digital twin` : "Your digital twin"} wide>
      {error && <div className={errorClass}>{error}</div>}

      <div className="mb-5 flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-white/60">
          {count} of {MAX_AVATARS} avatars
        </p>
        {count < MAX_AVATARS ? (
          <Link href="/studio?new=1" className="rounded-md bg-white px-4 py-2 text-sm font-medium text-black">
            Create new avatar
          </Link>
        ) : (
          <span className="text-xs text-white/50">Delete an avatar to make room for a new one.</span>
        )}
      </div>

      {count === 0 && !error && (
        <div className="rounded-md border border-white/10 p-6 text-center text-sm text-white/70">
          You have no saved avatar yet. Create your first digital twin in the studio.
        </div>
      )}

      <ul className="grid gap-3 sm:grid-cols-2">
        {(avatars ?? []).map((a) => (
          <li key={a.id} className="rounded-lg border border-white/10 bg-white/5 p-4">
            <div className="flex items-start justify-between gap-2">
              <h2 className="font-medium">{a.name}</h2>
              {a.is_active && (
                <span className="rounded-full bg-emerald-500/20 px-2 py-0.5 text-xs text-emerald-300">Active</span>
              )}
            </div>
            <p className="mt-1 text-sm text-white/60">{summarizeAvatar(a.params)}</p>
            <p className="mt-1 text-xs text-white/40">
              Updated {new Date(a.updated_at).toLocaleDateString()}
            </p>
            <div className="mt-3 flex flex-wrap gap-2">
              <Link href={`/studio?avatar=${a.id}`} className="rounded-md bg-white px-3 py-1.5 text-xs font-medium text-black">
                Edit
              </Link>
              {!a.is_active && (
                <button
                  className="rounded-md border border-white/20 px-3 py-1.5 text-xs disabled:opacity-50"
                  disabled={busyId === a.id}
                  onClick={() => makeActive(a)}
                >
                  Make active
                </button>
              )}
              <button
                className="rounded-md border border-red-400/40 px-3 py-1.5 text-xs text-red-300 disabled:opacity-50"
                disabled={busyId === a.id}
                onClick={() => remove(a)}
              >
                Delete
              </button>
            </div>
          </li>
        ))}
      </ul>

      <div className="mt-8 grid gap-3 sm:grid-cols-2">
        <Link href="/profile" className={`${secondaryButtonClass} block text-center`}>Profile and measurements</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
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
        <Link href="/dashboard" className={`${secondaryButtonClass} block text-center`}>My digital twin</Link>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}
'@

W "frontend\app\(app)\studio\page.tsx" @'
import { Suspense } from "react";
import StudioShell from "@/components/avatar/StudioShell";

export default function StudioPage() {
  return (
    <Suspense fallback={null}>
      <StudioShell />
    </Suspense>
  );
}
'@

W "frontend\app\(auth)\login\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { type FormEvent, useState } from "react";
import Shell from "@/components/auth/Shell";
import { buttonClass, errorClass, inputClass, labelClass } from "@/components/auth/styles";
import { getMe } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { getSupabase } from "@/lib/supabase/client";

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    if (!email.trim() || !password) return setError("Enter your email and password.");

    setBusy(true);
    try {
      const { data, error: signInError } = await getSupabase().auth.signInWithPassword({
        email: email.trim(),
        password,
      });
      if (signInError || !data.session) {
        setError(signInError?.message ?? "Could not log in.");
        return;
      }
      const me = await getMe(data.session.access_token);
      router.push(me.profile ? "/dashboard" : "/onboarding");
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Shell title="Log in">
      {error && <div className={errorClass}>{error}</div>}
      <form onSubmit={handleSubmit} className="space-y-4" noValidate>
        <div>
          <label className={labelClass} htmlFor="email">Email</label>
          <input id="email" type="email" autoComplete="email" className={inputClass} value={email} onChange={(e) => setEmail(e.target.value)} />
        </div>
        <div>
          <label className={labelClass} htmlFor="password">Password</label>
          <input id="password" type="password" autoComplete="current-password" className={inputClass} value={password} onChange={(e) => setPassword(e.target.value)} />
        </div>
        <button type="submit" className={buttonClass} disabled={busy}>
          {busy ? "Logging in..." : "Log in"}
        </button>
      </form>
      <p className="mt-4 text-sm text-white/60">
        New here? <Link href="/register" className="underline">Create an account</Link>
      </p>
    </Shell>
  );
}
'@

W "frontend\components\auth\Shell.tsx" @'
import type { ReactNode } from "react";

export default function Shell({
  title,
  children,
  wide = false,
}: {
  title: string;
  children: ReactNode;
  wide?: boolean;
}) {
  return (
    <main className="flex min-h-screen items-center justify-center bg-[#0b0f1a] px-4 py-8 text-white">
      <div
        className={`w-full ${wide ? "max-w-3xl" : "max-w-md"} rounded-xl border border-white/10 bg-[#0f1424] p-6`}
      >
        <h1 className="mb-4 text-xl font-semibold">{title}</h1>
        {children}
      </div>
    </main>
  );
}
'@

W "frontend\components\avatar\ControlPanel.tsx" @'
"use client";

import { type ReactNode, useState } from "react";
import {
  BODY_LIMITS,
  type BodyShape,
  FACE_LIMITS,
  type FaceShape,
  HAIR_LENGTH_LIMIT,
  type NumericBodyKey,
  type NumericFaceKey,
  calcBmi,
} from "@/lib/avatar/params";
import {
  BODY_SHAPE_OPTIONS,
  BROW_SHAPE_OPTIONS,
  EYE_SHAPE_OPTIONS,
  FACE_SHAPE_OPTIONS,
  FACIAL_HAIR_OPTIONS,
  HAIR_COLORS,
  HAIR_STYLE_OPTIONS,
  LIP_SHAPE_OPTIONS,
  NOSE_SHAPE_OPTIONS,
  type Option,
  SKIN_TONES,
} from "@/lib/avatar/options";
import { type ViewName, useAvatarStore } from "@/lib/state/avatarStore";
import SavePanel from "./SavePanel";

const VIEWS: ViewName[] = ["front", "side", "back", "face"];
type Tab = "face" | "body" | "style";

function SliderRow(props: {
  label: string;
  value: number;
  min: number;
  max: number;
  step: number;
  display: string;
  onChange: (v: number) => void;
}) {
  return (
    <label className="mb-4 block">
      <div className="mb-1 flex justify-between">
        <span>{props.label}</span>
        <span className="text-white/60">{props.display}</span>
      </div>
      <input
        type="range"
        className="w-full"
        min={props.min}
        max={props.max}
        step={props.step}
        value={props.value}
        onChange={(e) => props.onChange(Number(e.target.value))}
      />
    </label>
  );
}

function OptionRow(props: {
  label: string;
  options: Option[];
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <div className="mb-4">
      <div className="mb-1 text-white/70">{props.label}</div>
      <div className="flex flex-wrap gap-1.5">
        {props.options.map((o) => (
          <button
            key={o.value}
            type="button"
            aria-pressed={props.value === o.value}
            onClick={() => props.onChange(o.value)}
            className={`rounded-md border px-2 py-1 text-xs ${
              props.value === o.value ? "border-white bg-white/10" : "border-white/15"
            }`}
          >
            {o.label}
          </button>
        ))}
      </div>
    </div>
  );
}

function Swatches(props: {
  label: string;
  colors: string[];
  value: string;
  onChange: (c: string) => void;
  children?: ReactNode;
}) {
  return (
    <div className="mb-4">
      <div className="mb-2 text-white/70">{props.label}</div>
      <div className="flex flex-wrap items-center gap-2">
        {props.colors.map((c) => (
          <button
            key={c}
            type="button"
            aria-label={`${props.label} ${c}`}
            onClick={() => props.onChange(c)}
            style={{ background: c }}
            className={`h-7 w-7 rounded-full border-2 ${
              props.value.toLowerCase() === c.toLowerCase() ? "border-white" : "border-transparent"
            }`}
          />
        ))}
        {props.children}
      </div>
    </div>
  );
}

export default function ControlPanel() {
  const store = useAvatarStore();
  const { params, view } = store;
  const { body, face, appearance } = params;
  const [tab, setTab] = useState<Tab>("face");

  const bodySlider = (key: NumericBodyKey) => {
    const l = BODY_LIMITS[key];
    const val = body[key];
    return (
      <SliderRow
        key={key}
        label={l.label}
        value={val}
        min={l.min}
        max={l.max}
        step={l.step}
        display={l.unit ? `${val} ${l.unit}` : val.toFixed(2)}
        onChange={(v) => store.setBody(key, v)}
      />
    );
  };

  const faceSlider = (key: NumericFaceKey) => {
    const l = FACE_LIMITS[key];
    return (
      <SliderRow
        key={key}
        label={l.label}
        value={face[key]}
        min={l.min}
        max={l.max}
        step={l.step}
        display={face[key].toFixed(2)}
        onChange={(v) => store.setFaceNumber(key, v)}
      />
    );
  };

  const bmi = calcBmi(body.weight_kg, body.height_cm);
  const hairHasLength = appearance.hair_style !== "bald" && appearance.hair_style !== "buzz";

  return (
    <aside className="w-80 shrink-0 overflow-y-auto border-r border-white/10 bg-[#0f1424] p-5 text-sm text-white">
      <h1 className="mb-1 text-lg font-semibold">Digital Twin Studio</h1>
      <SavePanel />

      <div className="mb-4 flex gap-2">
        {VIEWS.map((v) => (
          <button
            key={v}
            onClick={() => store.setView(v)}
            className={`flex-1 rounded-md border px-2 py-1.5 capitalize ${
              view === v ? "border-white bg-white/10" : "border-white/15"
            }`}
          >
            {v}
          </button>
        ))}
      </div>

      <div className="mb-5 grid grid-cols-3 gap-1 rounded-md bg-white/5 p-1">
        {(["face", "body", "style"] as Tab[]).map((t) => (
          <button
            key={t}
            onClick={() => setTab(t)}
            className={`rounded px-2 py-1.5 text-xs capitalize ${tab === t ? "bg-white text-black" : "text-white/70"}`}
          >
            {t === "style" ? "Hair & skin" : t}
          </button>
        ))}
      </div>

      {tab === "face" && (
        <div>
          <OptionRow
            label="Face shape"
            options={FACE_SHAPE_OPTIONS}
            value={face.face_shape}
            onChange={(v) => store.setFaceShape(v as Exclude<FaceShape, "custom">)}
          />
          {(["face_width", "face_length", "forehead", "jaw", "chin"] as NumericFaceKey[]).map(faceSlider)}

          <OptionRow label="Eye shape" options={EYE_SHAPE_OPTIONS} value={face.eye_shape} onChange={(v) => store.setFaceOption("eye_shape", v as typeof face.eye_shape)} />
          {(["eye_size", "eye_spacing"] as NumericFaceKey[]).map(faceSlider)}

          <OptionRow label="Eyebrow shape" options={BROW_SHAPE_OPTIONS} value={face.eyebrow_shape} onChange={(v) => store.setFaceOption("eyebrow_shape", v as typeof face.eyebrow_shape)} />

          <OptionRow label="Nose shape" options={NOSE_SHAPE_OPTIONS} value={face.nose_shape} onChange={(v) => store.setFaceOption("nose_shape", v as typeof face.nose_shape)} />
          {faceSlider("nose_width")}

          <OptionRow label="Lip shape" options={LIP_SHAPE_OPTIONS} value={face.lip_shape} onChange={(v) => store.setFaceOption("lip_shape", v as typeof face.lip_shape)} />
          {faceSlider("lip_size")}
        </div>
      )}

      {tab === "body" && (
        <div>
          <OptionRow
            label="Body shape"
            options={BODY_SHAPE_OPTIONS}
            value={body.body_shape}
            onChange={(v) => store.setBodyShape(v as Exclude<BodyShape, "custom">)}
          />
          {body.body_shape === "custom" && (
            <p className="-mt-2 mb-4 text-xs text-white/50">Custom: you changed a shape slider.</p>
          )}
          {(
            [
              "height_cm",
              "weight_kg",
              "shoulder_cm",
              "chest_cm",
              "waist_cm",
              "hip_cm",
              "arm_ratio",
              "leg_ratio",
              "torso_ratio",
            ] as NumericBodyKey[]
          ).map(bodySlider)}
          <div className="mt-2 rounded-md bg-white/5 p-3">
            BMI: <b>{bmi.toFixed(1)}</b>
            <div className="mt-1 text-xs text-white/50">
              For information only. It does not drive styling advice.
            </div>
          </div>
        </div>
      )}

      {tab === "style" && (
        <div>
          <Swatches label="Skin tone" colors={SKIN_TONES} value={appearance.skin_tone} onChange={(c) => store.setAppearance({ skin_tone: c })} />

          <OptionRow label="Hair style" options={HAIR_STYLE_OPTIONS} value={appearance.hair_style} onChange={(v) => store.setAppearance({ hair_style: v as typeof appearance.hair_style })} />
          {hairHasLength && (
            <SliderRow
              label={HAIR_LENGTH_LIMIT.label}
              value={appearance.hair_length}
              min={HAIR_LENGTH_LIMIT.min}
              max={HAIR_LENGTH_LIMIT.max}
              step={HAIR_LENGTH_LIMIT.step}
              display={appearance.hair_length.toFixed(2)}
              onChange={(v) => store.setAppearance({ hair_length: v })}
            />
          )}
          <Swatches label="Hair colour" colors={HAIR_COLORS} value={appearance.hair_color} onChange={(c) => store.setAppearance({ hair_color: c })}>
            <input
              type="color"
              aria-label="Custom hair colour"
              value={appearance.hair_color}
              onChange={(e) => store.setAppearance({ hair_color: e.target.value })}
              className="h-7 w-9 cursor-pointer rounded border border-white/20 bg-transparent"
            />
          </Swatches>

          <OptionRow label="Facial hair (optional)" options={FACIAL_HAIR_OPTIONS} value={appearance.facial_hair} onChange={(v) => store.setAppearance({ facial_hair: v as typeof appearance.facial_hair })} />
        </div>
      )}

      <button onClick={store.reset} className="mt-2 w-full rounded-md border border-white/15 py-2">
        Reset avatar
      </button>
    </aside>
  );
}
'@

W "frontend\components\avatar\ProfilePrefill.tsx" @'
"use client";

import { useEffect } from "react";
import { getMe } from "@/lib/api/account";
import { useSession } from "@/lib/auth/useSession";
import { useAvatarStore } from "@/lib/state/avatarStore";

// Signed-in people start from their saved height and weight. Does nothing for guests, and never
// overwrites changes the person has already made in the studio.
export default function ProfilePrefill() {
  const { session } = useSession();
  const token = session?.access_token;

  useEffect(() => {
    if (!token) return;
    let cancelled = false;
    getMe(token)
      .then((me) => {
        if (cancelled) return;
        const { height_cm, weight_kg } = me.measurements;
        const store = useAvatarStore.getState();
        if (height_cm !== null && weight_kg !== null && !store.dirty && store.avatarId === null) {
          store.loadFromProfile(height_cm, weight_kg);
        }
      })
      .catch(() => {
        /* the studio still works with the default avatar */
      });
    return () => {
      cancelled = true;
    };
  }, [token]);

  return null;
}
'@

W "frontend\components\avatar\SavePanel.tsx" @'
"use client";

import Link from "next/link";
import { useState } from "react";
import { createAvatar, updateAvatar } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { useSession } from "@/lib/auth/useSession";
import { hasUnsavedChanges, useAvatarStore } from "@/lib/state/avatarStore";

export default function SavePanel() {
  const { session, loading } = useSession();
  const token = session?.access_token;
  const avatarId = useAvatarStore((s) => s.avatarId);
  const name = useAvatarStore((s) => s.avatarName);
  const unsaved = useAvatarStore((s) => hasUnsavedChanges(s));
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  async function save() {
    if (!token) return;
    const store = useAvatarStore.getState();
    const trimmed = store.avatarName.trim();
    if (!trimmed) {
      setError("Give your avatar a name first.");
      setMessage(null);
      return;
    }
    const params = store.params;
    setBusy(true);
    setError(null);
    setMessage(null);
    try {
      const record = store.avatarId
        ? await updateAvatar(token, store.avatarId, { name: trimmed, params })
        : await createAvatar(token, { name: trimmed, params });
      useAvatarStore.getState().markSaved(record.id, record.name, params);
      setMessage("Saved.");
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }

  if (!token) {
    return (
      <div className="mb-5 rounded-md border border-white/10 bg-white/5 p-3 text-xs text-white/70">
        {loading ? (
          "Checking your session..."
        ) : (
          <>
            <Link href="/login" className="underline">Log in</Link> to save your avatar.
          </>
        )}
      </div>
    );
  }

  return (
    <div className="mb-5 rounded-md border border-white/10 bg-white/5 p-3">
      <label className="mb-1 block text-xs text-white/60" htmlFor="avatar-name">
        Avatar name
      </label>
      <input
        id="avatar-name"
        maxLength={60}
        value={name}
        placeholder="For example: Everyday me"
        onChange={(e) => useAvatarStore.getState().setAvatarName(e.target.value)}
        className="w-full rounded-md border border-white/15 bg-[#0b0f1a] px-3 py-2 text-sm text-white outline-none focus:border-white/50"
      />
      <button
        onClick={save}
        disabled={busy || (avatarId !== null && !unsaved)}
        className="mt-2 w-full rounded-md bg-white px-3 py-2 text-sm font-medium text-black disabled:opacity-50"
      >
        {busy ? "Saving..." : avatarId ? "Save changes" : "Save as new avatar"}
      </button>
      {avatarId !== null && unsaved && (
        <button
          onClick={() => useAvatarStore.getState().revertToSaved()}
          disabled={busy}
          className="mt-2 w-full rounded-md border border-white/20 px-3 py-2 text-sm disabled:opacity-50"
        >
          Discard changes
        </button>
      )}
      {message && <p className="mt-2 text-xs text-emerald-300">{message}</p>}
      {error && <p className="mt-2 text-xs text-red-300">{error}</p>}
      {avatarId !== null && !unsaved && !message && <p className="mt-2 text-xs text-white/50">All changes saved.</p>}
      <Link href="/dashboard" className="mt-3 block text-xs underline text-white/70">
        My avatars
      </Link>
    </div>
  );
}
'@

W "frontend\components\avatar\StudioShell.tsx" @'
"use client";

import { useSearchParams } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { getAvatar, listAvatars } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { useSession } from "@/lib/auth/useSession";
import { hasUnsavedChanges, useAvatarStore } from "@/lib/state/avatarStore";
import AvatarCanvas from "./AvatarCanvas";
import ControlPanel from "./ControlPanel";
import ProfilePrefill from "./ProfilePrefill";

// /studio?avatar=<id> edits a saved avatar, /studio?new=1 starts a fresh one, and plain /studio
// opens the active avatar for signed-in people (or the default look for guests).
export default function StudioShell() {
  const search = useSearchParams();
  const avatarParam = search?.get("avatar") ?? null;
  const wantsNew = search?.get("new") === "1";
  const { session } = useSession();
  const token = session?.access_token;
  const handled = useRef<string | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const unsaved = useAvatarStore((s) => hasUnsavedChanges(s));

  useEffect(() => {
    const key = `${avatarParam ?? ""}|${wantsNew ? "new" : ""}`;

    if (wantsNew && !avatarParam) {
      if (handled.current !== key) {
        handled.current = key;
        useAvatarStore.getState().newAvatar();
      }
      return;
    }
    if (!token || handled.current === key) return;
    handled.current = key;
    setLoadError(null);

    if (avatarParam) {
      getAvatar(token, avatarParam)
        .then((record) => useAvatarStore.getState().loadAvatar(record.id, record.name, record.params))
        .catch((e) => setLoadError(errorMessage(e)));
    } else {
      listAvatars(token)
        .then((list) => {
          const store = useAvatarStore.getState();
          const active = list.find((a) => a.is_active);
          if (active && store.avatarId === null && !store.dirty) {
            store.loadAvatar(active.id, active.name, active.params);
          }
        })
        .catch(() => {
          /* the studio still works with the default avatar */
        });
    }
  }, [avatarParam, wantsNew, token]);

  // Warn before closing the tab with unsaved work (only useful for people who can save).
  useEffect(() => {
    if (!unsaved || !token) return;
    const warn = (e: BeforeUnloadEvent) => {
      e.preventDefault();
      e.returnValue = "";
    };
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [unsaved, token]);

  return (
    <main className="flex h-screen w-screen">
      <ProfilePrefill />
      <ControlPanel />
      <div className="relative flex-1">
        {loadError && (
          <div className="absolute left-4 right-4 top-4 z-10 rounded-md bg-red-500/20 px-3 py-2 text-sm text-red-200">
            Could not open that avatar: {loadError}
          </div>
        )}
        <AvatarCanvas />
      </div>
    </main>
  );
}
'@

W "frontend\lib\api\avatars.test.ts" @'
import { afterEach, describe, expect, it, vi } from "vitest";
import { DEFAULT_PARAMS } from "../avatar/params";
import {
  activateAvatar,
  createAvatar,
  deleteAvatar,
  getAvatar,
  listAvatars,
  updateAvatar,
} from "./avatars";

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

describe("avatar api", () => {
  it("lists avatars with the bearer token", async () => {
    const fn = mockFetch([]);
    await listAvatars("tok");
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/avatars");
    expect(init.headers.Authorization).toBe("Bearer tok");
  });

  it("creates an avatar with POST and the full avatar numbers", async () => {
    const fn = mockFetch({});
    await createAvatar("tok", { name: "Me", params: DEFAULT_PARAMS });
    const [, init] = fn.mock.calls[0];
    expect(init.method).toBe("POST");
    const sent = JSON.parse(init.body);
    expect(sent.name).toBe("Me");
    expect(sent.params.schema_version).toBe(2);
    expect(sent.params.face.jaw).toBe(0.5);
  });

  it("updates, activates, reads and deletes by id", async () => {
    const fn = mockFetch({});
    await updateAvatar("tok", "abc", { name: "New" });
    await activateAvatar("tok", "abc");
    await getAvatar("tok", "abc");
    await deleteAvatar("tok", "abc");
    const calls = fn.mock.calls.map(([url, init]) => [String(url), init.method ?? "GET"]);
    expect(calls[0][0]).toContain("/api/v1/avatars/abc");
    expect(calls[0][1]).toBe("PUT");
    expect(calls[1][0]).toContain("/api/v1/avatars/abc/activate");
    expect(calls[1][1]).toBe("POST");
    expect(calls[2][1]).toBe("GET");
    expect(calls[3][1]).toBe("DELETE");
  });

  it("escapes the id in the address", async () => {
    const fn = mockFetch({});
    await getAvatar("tok", "../me");
    expect(String(fn.mock.calls[0][0])).not.toContain("/../");
  });

  it("turns backend errors into ApiError", async () => {
    mockFetch({ error: { code: "avatar_limit_reached", message: "full", details: null, request_id: "r" } }, 409);
    await expect(createAvatar("tok", { name: "x", params: DEFAULT_PARAMS })).rejects.toMatchObject({
      status: 409,
      code: "avatar_limit_reached",
    });
  });
});
'@

W "frontend\lib\api\avatars.ts" @'
import type { AvatarParams } from "../avatar/params";
import { apiFetch } from "./client";

export interface AvatarRecord {
  id: string;
  name: string;
  is_active: boolean;
  params: unknown; // read it with migrateParams before use
  schema_version: number;
  created_at: string;
  updated_at: string;
}

export interface AvatarVersionRecord {
  id: string;
  schema_version: number;
  created_at: string;
}

export interface AvatarCreateInput {
  name: string;
  params: AvatarParams;
  make_active?: boolean;
}

export interface AvatarUpdateInput {
  name?: string;
  params?: AvatarParams;
}

const authHeaders = (token: string) => ({ Authorization: `Bearer ${token}` });
const path = (id: string) => `/avatars/${encodeURIComponent(id)}`;

export const listAvatars = (token: string) =>
  apiFetch<AvatarRecord[]>("/avatars", { headers: authHeaders(token) });

export const getAvatar = (token: string, id: string) =>
  apiFetch<AvatarRecord>(path(id), { headers: authHeaders(token) });

export const createAvatar = (token: string, body: AvatarCreateInput) =>
  apiFetch<AvatarRecord>("/avatars", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const updateAvatar = (token: string, id: string, body: AvatarUpdateInput) =>
  apiFetch<AvatarRecord>(path(id), {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const activateAvatar = (token: string, id: string) =>
  apiFetch<AvatarRecord>(`${path(id)}/activate`, { method: "POST", headers: authHeaders(token) });

export const deleteAvatar = (token: string, id: string) =>
  apiFetch<{ status: string }>(path(id), { method: "DELETE", headers: authHeaders(token) });

export const listVersions = (token: string, id: string) =>
  apiFetch<AvatarVersionRecord[]>(`${path(id)}/versions`, { headers: authHeaders(token) });
'@

W "frontend\lib\avatar\summary.test.ts" @'
import { describe, expect, it } from "vitest";
import { DEFAULT_PARAMS } from "./params";
import { summarizeAvatar } from "./summary";

describe("summarizeAvatar", () => {
  it("describes the default avatar", () => {
    expect(summarizeAvatar(DEFAULT_PARAMS)).toBe("172 cm, Custom body, Short hair");
  });

  it("uses the body shape and hair style names", () => {
    const p = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
    p.body.height_cm = 180.4;
    p.body.body_shape = "inverted_triangle";
    p.appearance.hair_style = "long";
    expect(summarizeAvatar(p)).toBe("180 cm, Inverted triangle body, Long hair");
  });

  it("handles a bald avatar", () => {
    const p = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
    p.appearance.hair_style = "bald";
    expect(summarizeAvatar(p)).toBe("172 cm, Custom body, Bald");
  });

  it("does not break on garbage from the server", () => {
    expect(summarizeAvatar(null)).toBe("172 cm, Custom body, Short hair");
    expect(summarizeAvatar({ body: { height_cm: "tall" } })).toBe("172 cm, Custom body, Short hair");
  });
});
'@

W "frontend\lib\avatar\summary.ts" @'
import { BODY_SHAPE_OPTIONS, HAIR_STYLE_OPTIONS, type Option } from "./options";
import { migrateParams } from "./params";

const labelOf = (options: Option[], value: string) =>
  options.find((o) => o.value === value)?.label ?? value;

// One short line describing a saved avatar, for the dashboard. Accepts untrusted data.
export function summarizeAvatar(raw: unknown): string {
  const p = migrateParams(raw);
  const body =
    p.body.body_shape === "custom"
      ? "Custom body"
      : `${labelOf(BODY_SHAPE_OPTIONS, p.body.body_shape)} body`;
  const hair =
    p.appearance.hair_style === "bald"
      ? "Bald"
      : `${labelOf(HAIR_STYLE_OPTIONS, p.appearance.hair_style)} hair`;
  return `${Math.round(p.body.height_cm)} cm, ${body}, ${hair}`;
}
'@

W "frontend\lib\state\avatarSaved.test.ts" @'
import { beforeEach, describe, expect, it } from "vitest";
import { DEFAULT_PARAMS } from "../avatar/params";
import { hasUnsavedChanges, useAvatarStore } from "./avatarStore";

const state = () => useAvatarStore.getState();
const status = () => hasUnsavedChanges(state());

beforeEach(() => {
  state().newAvatar();
});

function savedAvatar() {
  const p = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
  p.body.height_cm = 185;
  p.face.face_shape = "heart";
  p.appearance.hair_style = "long";
  return p;
}

describe("saved avatar tracking", () => {
  it("starts as a new avatar with nothing to save", () => {
    expect(state().avatarId).toBeNull();
    expect(state().avatarName).toBe("");
    expect(status()).toBe(false);
  });

  it("counts edits to a new avatar as unsaved", () => {
    state().setBody("height_cm", 180);
    expect(status()).toBe(true);
  });

  it("loads a saved avatar as saved, with its name", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    expect(state().avatarId).toBe("id-1");
    expect(state().avatarName).toBe("My twin");
    expect(state().params.body.height_cm).toBe(185);
    expect(state().params.face.face_shape).toBe("heart");
    expect(status()).toBe(false);
  });

  it("repairs bad data when loading", () => {
    state().loadAvatar("id-1", "Odd", { body: { height_cm: 9999 }, appearance: { hair_style: "mohawk" } });
    expect(state().params.body.height_cm).toBe(210);
    expect(state().params.appearance.hair_style).toBe("short");
  });

  it("notices changes to a loaded avatar, and a changed name", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().setFaceNumber("eye_size", 0.9);
    expect(status()).toBe(true);
    state().revertToSaved();
    expect(status()).toBe(false);
    state().setAvatarName("Renamed");
    expect(status()).toBe(true);
    state().setAvatarName("  My twin ");
    expect(status()).toBe(false);
  });

  it("revert puts the saved numbers and name back", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().setBody("height_cm", 150);
    state().setAvatarName("Other");
    state().revertToSaved();
    expect(state().params.body.height_cm).toBe(185);
    expect(state().avatarName).toBe("My twin");
    expect(state().dirty).toBe(false);
  });

  it("revert does nothing for an avatar that was never saved", () => {
    state().setBody("height_cm", 150);
    state().revertToSaved();
    expect(state().params.body.height_cm).toBe(150);
  });

  it("marks the current numbers as saved after a save", () => {
    state().setBody("height_cm", 190);
    state().setAvatarName("Fresh");
    state().markSaved("id-9", "Fresh", state().params);
    expect(state().avatarId).toBe("id-9");
    expect(status()).toBe(false);
    state().setBody("height_cm", 191);
    expect(status()).toBe(true);
  });

  it("reset keeps the open avatar but shows the default look as unsaved", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().reset();
    expect(state().avatarId).toBe("id-1");
    expect(state().params).toEqual(DEFAULT_PARAMS);
    expect(status()).toBe(true);
  });

  it("a new avatar clears everything", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().newAvatar();
    expect(state().avatarId).toBeNull();
    expect(state().avatarName).toBe("");
    expect(state().params).toEqual(DEFAULT_PARAMS);
    expect(status()).toBe(false);
  });
});
'@

W "frontend\lib\state\avatarStore.ts" @'
import { create } from "zustand";
import { applyBodyShape, applyFaceShape } from "../avatar/presets";
import {
  type AppearanceParams,
  type AvatarParams,
  BODY_LIMITS,
  type BodyShape,
  DEFAULT_PARAMS,
  type EnumFaceKey,
  FACE_LIMITS,
  type FaceParams,
  type FaceShape,
  type NumericBodyKey,
  type NumericFaceKey,
  clamp,
  migrateParams,
} from "../avatar/params";

export type ViewName = "front" | "side" | "back" | "face";

// Sliders that define the overall body / face shape. Moving one makes the shape "custom".
const SHAPE_BODY_KEYS: NumericBodyKey[] = ["shoulder_cm", "chest_cm", "waist_cm", "hip_cm"];
const SHAPE_FACE_KEYS: NumericFaceKey[] = ["face_width", "face_length", "forehead", "jaw", "chin"];

interface AvatarState {
  params: AvatarParams;
  view: ViewName;
  dirty: boolean; // true once the user has changed something
  avatarId: string | null; // the saved avatar being edited, or null for a new one
  avatarName: string;
  savedName: string; // the name as last saved
  savedSnapshot: string | null; // the numbers as last saved, as text
  setBody: (key: NumericBodyKey, value: number) => void;
  setBodyShape: (shape: Exclude<BodyShape, "custom">) => void;
  setFaceNumber: (key: NumericFaceKey, value: number) => void;
  setFaceShape: (shape: Exclude<FaceShape, "custom">) => void;
  setFaceOption: <K extends EnumFaceKey>(key: K, value: FaceParams[K]) => void;
  setAppearance: (patch: Partial<AppearanceParams>) => void;
  setView: (v: ViewName) => void;
  loadFromProfile: (heightCm: number, weightKg: number) => void;
  setAvatarName: (name: string) => void;
  loadAvatar: (id: string, name: string, params: unknown) => void;
  markSaved: (id: string, name: string, params: AvatarParams) => void;
  revertToSaved: () => void;
  newAvatar: () => void;
  reset: () => void;
}

export const useAvatarStore = create<AvatarState>((set) => ({
  params: DEFAULT_PARAMS,
  view: "front",
  dirty: false,
  avatarId: null,
  avatarName: "",
  savedName: "",
  savedSnapshot: null,

  setBody: (key, value) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        body: {
          ...s.params.body,
          [key]: clamp(value, BODY_LIMITS[key].min, BODY_LIMITS[key].max),
          body_shape: SHAPE_BODY_KEYS.includes(key) ? "custom" : s.params.body.body_shape,
        },
      },
    })),

  setBodyShape: (shape) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        body: {
          ...s.params.body,
          ...applyBodyShape(shape, s.params.body.weight_kg, s.params.body.height_cm),
          body_shape: shape,
        },
      },
    })),

  setFaceNumber: (key, value) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        face: {
          ...s.params.face,
          [key]: clamp(value, FACE_LIMITS[key].min, FACE_LIMITS[key].max),
          face_shape: SHAPE_FACE_KEYS.includes(key) ? "custom" : s.params.face.face_shape,
        } as FaceParams,
      },
    })),

  setFaceShape: (shape) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        face: { ...s.params.face, ...applyFaceShape(shape), face_shape: shape },
      },
    })),

  setFaceOption: (key, value) =>
    set((s) => ({
      dirty: true,
      params: { ...s.params, face: { ...s.params.face, [key]: value } as FaceParams },
    })),

  setAppearance: (patch) =>
    set((s) => ({
      dirty: true,
      params: { ...s.params, appearance: { ...s.params.appearance, ...patch } },
    })),

  setView: (view) => set({ view }),

  // Start from the person's saved height and weight. Does not count as a user edit.
  loadFromProfile: (heightCm, weightKg) =>
    set((s) => {
      const height_cm = clamp(heightCm, BODY_LIMITS.height_cm.min, BODY_LIMITS.height_cm.max);
      const weight_kg = clamp(weightKg, BODY_LIMITS.weight_kg.min, BODY_LIMITS.weight_kg.max);
      return {
        dirty: false,
        params: {
          ...s.params,
          body: {
            ...s.params.body,
            height_cm,
            weight_kg,
            ...applyBodyShape("rectangle", weight_kg, height_cm),
            body_shape: "rectangle",
          },
        },
      };
    }),

  setAvatarName: (avatarName) => set({ avatarName }),

  // Open a saved avatar. Untrusted data is checked and repaired by migrateParams.
  loadAvatar: (id, name, raw) => {
    const params = migrateParams(raw);
    set({
      params,
      avatarId: id,
      avatarName: name,
      savedName: name,
      savedSnapshot: JSON.stringify(params),
      dirty: false,
    });
  },

  // Remember that the current numbers and name are now saved.
  markSaved: (id, name, params) =>
    set({
      avatarId: id,
      avatarName: name,
      savedName: name,
      savedSnapshot: JSON.stringify(params),
      dirty: false,
    }),

  revertToSaved: () =>
    set((s) =>
      s.savedSnapshot === null
        ? {}
        : {
            params: migrateParams(JSON.parse(s.savedSnapshot)),
            avatarName: s.savedName,
            dirty: false,
          },
    ),

  // Start a fresh, unsaved avatar.
  newAvatar: () =>
    set({
      params: DEFAULT_PARAMS,
      view: "front",
      dirty: false,
      avatarId: null,
      avatarName: "",
      savedName: "",
      savedSnapshot: null,
    }),

  // Back to the default look. Keeps which saved avatar is open, so nothing is lost until saved.
  reset: () => set({ params: DEFAULT_PARAMS, view: "front", dirty: false }),
}));

export interface SaveStatusInput {
  params: AvatarParams;
  avatarId: string | null;
  avatarName: string;
  savedName: string;
  savedSnapshot: string | null;
  dirty: boolean;
}

// Are there changes that are not saved yet?
export function hasUnsavedChanges(s: SaveStatusInput): boolean {
  if (s.avatarId === null) return s.dirty;
  return JSON.stringify(s.params) !== s.savedSnapshot || s.avatarName.trim() !== s.savedName;
}
'@

Push-Location (Join-Path $root "backend")
Write-Host "[2/6] Updating database tables (alembic upgrade head)..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m alembic upgrade head
$migrationOk = ($LASTEXITCODE -eq 0)

Write-Host "[3/6] Running backend tests..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m pytest
$backendOk = ($LASTEXITCODE -eq 0)

$dbOk = $false
if ($migrationOk) {
  Write-Host "[4/6] Checking tables, security and the one-active-avatar rule in the real database..." -ForegroundColor Cyan
  $env:RUN_DB_TESTS = "1"
  & .\.venv\Scripts\python.exe -m pytest tests/test_db_integration.py
  $dbOk = ($LASTEXITCODE -eq 0)
  Remove-Item Env:RUN_DB_TESTS -ErrorAction SilentlyContinue
}
Pop-Location

Push-Location (Join-Path $root "frontend")
Write-Host "[5/6] Checking TypeScript types (npx tsc --noEmit)..." -ForegroundColor Cyan
& npx.cmd tsc --noEmit
$typesOk = ($LASTEXITCODE -eq 0)

Write-Host "[6/6] Running frontend tests..." -ForegroundColor Cyan
& npm.cmd test
$frontendOk = ($LASTEXITCODE -eq 0)
Pop-Location

function Show($label, $ok) { Write-Host ($label + ": " + $(if ($ok) { "PASSED" } else { "FAILED" })) }
Write-Host ""
Write-Host "================ RESULT ================" -ForegroundColor Cyan
Show "Database migration        " $migrationOk
Show "Tables/security in DB      " $dbOk
Show "Backend tests              " $backendOk
Show "TypeScript type check      " $typesOk
Show "Frontend tests             " $frontendOk
Write-Host ""
Write-Host "NEXT STEPS" -ForegroundColor Yellow
Write-Host "1. Restart the backend: cd backend ; uvicorn app.main:app --reload"
Write-Host "2. Restart the frontend: cd frontend ; npm run dev"
Write-Host "3. Log in. You land on http://localhost:3000/dashboard. Create, save, edit and delete avatars."
Write-Host "4. Then: git add . ; git commit -m 'feat: sprint 5 saved avatars and dashboard' ; git push"
