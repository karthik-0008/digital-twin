# =====================================================================
# setup-sprint2.ps1
# Sprint 2: registration, login, consent, profile, account deletion.
# Adds/updates all files, installs libraries, creates the database tables
# (alembic upgrade head runs against your Supabase database), runs all tests.
#
# HOW TO RUN (PowerShell, from the project root = folder containing backend and frontend):
#   powershell -ExecutionPolicy Bypass -File .\setup-sprint2.ps1
# Safe to run again: files are overwritten, .env values are only added/updated.
# =====================================================================
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root "backend")) -or -not (Test-Path (Join-Path $root "frontend"))) {
  throw "Run this from the project root (the folder that contains backend and frontend)."
}
Write-Host "Project root: $root" -ForegroundColor Cyan

function W($p, $c) {
  $full = Join-Path $root $p
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding $false))
}

function Get-EnvValue($key) {
  $path = Join-Path $root ".env"
  if (-not (Test-Path $path)) { return "" }
  foreach ($line in Get-Content $path) {
    if ($line -match ('^\s*' + $key + '\s*=\s*(.*)$')) { return $Matches[1].Trim() }
  }
  return ""
}

function Set-EnvValue($key, $value) {
  $path = Join-Path $root ".env"
  $lines = @()
  if (Test-Path $path) { $lines = @(Get-Content $path) }
  $lines = @($lines | Where-Object { $_ -notmatch ('^\s*' + $key + '\s*=') })
  $lines += ($key + "=" + $value)
  [System.IO.File]::WriteAllLines($path, $lines, (New-Object System.Text.UTF8Encoding $false))
}

Write-Host "[1/7] Writing project files..." -ForegroundColor Cyan
W ".env.example" @'
# Copy to .env (project root) and fill in real values. NEVER commit .env.
ENVIRONMENT=development
LOG_LEVEL=INFO
FRONTEND_ORIGIN=http://localhost:3000
# Supabase: Connect > Session pooler connection string
DATABASE_URL=postgresql://USER:PASSWORD@HOST:5432/postgres
# Supabase project URL, e.g. https://xxxx.supabase.co
SUPABASE_URL=
# Publishable (anon) key: Project Settings > API Keys. Safe to expose to the browser.
SUPABASE_ANON_KEY=
# Secret (service role) key. SERVER ONLY, never in the frontend. Needed only for account deletion.
SUPABASE_SERVICE_ROLE_KEY=
'@

W "README.md" @'
# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (done)
- Sprint 2: registration, login, consent, profile, account deletion (this sprint)
- Planned, not implemented: measurements/BMI, avatar saving, recommendations, try-on, shopping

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

W "backend\alembic\env.py" @'
from logging.config import fileConfig

from alembic import context
from sqlalchemy import engine_from_config, pool

import app.models  # noqa: F401  (registers all tables on Base.metadata)
from app.core.config import get_settings
from app.db.base import Base

config = context.config
if config.config_file_name is not None:
    fileConfig(config.config_file_name)

url = get_settings().sqlalchemy_url
if not url:
    raise RuntimeError("DATABASE_URL is not set (see .env.example)")
config.set_main_option("sqlalchemy.url", url.replace("%", "%%"))

target_metadata = Base.metadata


def run_migrations_offline() -> None:
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    connectable = engine_from_config(
        config.get_section(config.config_ini_section, {}),
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )
    with connectable.connect() as connection:
        context.configure(connection=connection, target_metadata=target_metadata)
        with context.begin_transaction():
            context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
'@

W "backend\alembic\versions\0001_profiles_and_consents.py" @'
"""profiles and consents

Revision ID: 0001
Revises:
Create Date: 2026-11-28
"""
import sqlalchemy as sa
from alembic import op

revision = "0001"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "profiles",
        sa.Column("user_id", sa.Uuid(), primary_key=True),
        sa.Column("name", sa.String(80), nullable=False),
        sa.Column("age", sa.Integer(), nullable=False),
        sa.Column("gender", sa.String(20), nullable=True),
        sa.Column("country", sa.String(60), nullable=False),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
        sa.CheckConstraint("age >= 18 AND age <= 120", name="ck_profiles_age"),
    )
    op.create_table(
        "consents",
        sa.Column(
            "id", sa.Uuid(), primary_key=True, server_default=sa.text("gen_random_uuid()")
        ),
        sa.Column("user_id", sa.Uuid(), nullable=False),
        sa.Column("type", sa.String(40), nullable=False),
        sa.Column("version", sa.String(20), nullable=False),
        sa.Column("granted", sa.Boolean(), nullable=False),
        sa.Column(
            "granted_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
    )
    op.create_index("ix_consents_user_id", "consents", ["user_id"])

    # Row-level security ON with no policies: nobody can reach these tables through Supabase's
    # public API. The backend connects with the database role and filters by user id itself.
    op.execute("ALTER TABLE profiles ENABLE ROW LEVEL SECURITY")
    op.execute("ALTER TABLE consents ENABLE ROW LEVEL SECURITY")


def downgrade() -> None:
    op.drop_index("ix_consents_user_id", table_name="consents")
    op.drop_table("consents")
    op.drop_table("profiles")
'@

W "backend\app\api\v1\consents.py" @'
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
'@

W "backend\app\api\v1\me.py" @'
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
'@

W "backend\app\api\v1\profile.py" @'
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
'@

W "backend\app\api\v1\router.py" @'
from fastapi import APIRouter

from app.api.v1 import consents, health, me, profile

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(profile.router)
api_router.include_router(consents.router)
'@

W "backend\app\core\auth.py" @'
import logging
import uuid
from dataclasses import dataclass

import httpx
from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.core.config import Settings, get_settings
from app.core.errors import AppError

logger = logging.getLogger("app.auth")
_bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class AuthUser:
    id: uuid.UUID
    email: str | None


def verify_token(token: str, settings: Settings) -> AuthUser:
    """Ask Supabase Auth who owns this access token."""
    base = settings.supabase_base_url
    if not base or not settings.supabase_anon_key:
        raise AppError("auth_not_configured", "Authentication is not configured on the server", 503)
    try:
        resp = httpx.get(
            f"{base}/auth/v1/user",
            headers={"apikey": settings.supabase_anon_key, "Authorization": f"Bearer {token}"},
            timeout=5.0,
        )
    except httpx.HTTPError:
        logger.exception("Auth provider unreachable")
        raise AppError("auth_unavailable", "Authentication service is unavailable", 503)

    if resp.status_code in (401, 403):
        raise AppError("invalid_token", "Invalid or expired session", 401)
    if resp.status_code != 200:
        logger.error("Unexpected auth provider status %s", resp.status_code)
        raise AppError("auth_unavailable", "Authentication service is unavailable", 503)

    try:
        data = resp.json()
        return AuthUser(id=uuid.UUID(str(data["id"])), email=data.get("email"))
    except (KeyError, ValueError, TypeError, AttributeError):
        raise AppError("invalid_token", "Invalid or expired session", 401)


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(_bearer),
    settings: Settings = Depends(get_settings),
) -> AuthUser:
    if credentials is None or not credentials.credentials:
        raise AppError("not_authenticated", "Authentication required", 401)
    return verify_token(credentials.credentials, settings)
'@

W "backend\app\core\config.py" @'
from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

# backend/app/core/config.py -> project root is three levels above the "core" folder
ROOT_ENV = Path(__file__).resolve().parents[3] / ".env"


def normalize_database_url(url: str | None) -> str | None:
    """Supabase gives postgresql://...; SQLAlchemy needs the psycopg driver name."""
    if not url:
        return None
    for prefix in ("postgresql://", "postgres://"):
        if url.startswith(prefix):
            return "postgresql+psycopg://" + url[len(prefix):]
    return url


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ROOT_ENV, env_file_encoding="utf-8", extra="ignore")

    environment: str = "development"
    log_level: str = "INFO"
    frontend_origin: str = "http://localhost:3000"
    database_url: str | None = None
    supabase_url: str | None = None
    supabase_anon_key: str | None = None
    supabase_service_role_key: str | None = None

    @property
    def sqlalchemy_url(self) -> str | None:
        return normalize_database_url(self.database_url)

    @property
    def supabase_base_url(self) -> str | None:
        if not self.supabase_url:
            return None
        return self.supabase_url.strip().rstrip("/")


@lru_cache
def get_settings() -> Settings:
    return Settings()
'@

W "backend\app\db\session.py" @'
from collections.abc import Iterator
from functools import lru_cache

from fastapi import Depends
from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import Settings, get_settings
from app.core.errors import AppError


@lru_cache
def get_engine(url: str) -> Engine:
    return create_engine(url, pool_pre_ping=True, pool_size=3, max_overflow=2)


@lru_cache
def get_sessionmaker(url: str) -> sessionmaker:
    return sessionmaker(bind=get_engine(url), autoflush=False, expire_on_commit=False)


def check_connection(url: str) -> None:
    with get_engine(url).connect() as conn:
        conn.execute(text("select 1"))


def get_db(settings: Settings = Depends(get_settings)) -> Iterator[Session]:
    url = settings.sqlalchemy_url
    if not url:
        raise AppError("database_not_configured", "DATABASE_URL is not set", 503)
    db = get_sessionmaker(url)()
    try:
        yield db
    finally:
        db.close()
'@

W "backend\app\models\__init__.py" @'
"""Database models. Import them here so Base.metadata knows every table."""
from app.models.consent import Consent
from app.models.profile import Profile

__all__ = ["Consent", "Profile"]
'@

W "backend\app\models\consent.py" @'
import uuid
from datetime import datetime, timezone

from sqlalchemy import Boolean, DateTime, String, Uuid, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


def _now() -> datetime:
    return datetime.now(timezone.utc)


class Consent(Base):
    """Append-only consent log. The newest row per (user, type) is the current state."""

    __tablename__ = "consents"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, index=True)
    type: Mapped[str] = mapped_column(String(40))
    version: Mapped[str] = mapped_column(String(20))
    granted: Mapped[bool] = mapped_column(Boolean)
    granted_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=_now, server_default=func.now()
    )
'@

W "backend\app\models\profile.py" @'
import uuid
from datetime import datetime

from sqlalchemy import DateTime, Integer, String, Uuid, func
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
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )
'@

W "backend\app\repositories\consents.py" @'
import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models.consent import Consent


def add_consent(
    db: Session, user_id: uuid.UUID, consent_type: str, version: str, granted: bool
) -> Consent:
    consent = Consent(user_id=user_id, type=consent_type, version=version, granted=granted)
    db.add(consent)
    db.commit()
    db.refresh(consent)
    return consent


def list_consents(db: Session, user_id: uuid.UUID) -> list[Consent]:
    stmt = select(Consent).where(Consent.user_id == user_id).order_by(Consent.granted_at.desc())
    return list(db.scalars(stmt))


def has_active_consent(db: Session, user_id: uuid.UUID, consent_type: str) -> bool:
    stmt = (
        select(Consent)
        .where(Consent.user_id == user_id, Consent.type == consent_type)
        .order_by(Consent.granted_at.desc())
        .limit(1)
    )
    latest = db.scalars(stmt).first()
    return bool(latest and latest.granted)


def delete_all_consents(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Consent).where(Consent.user_id == user_id))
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


def delete_profile(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(Profile).where(Profile.user_id == user_id))
    db.commit()
'@

W "backend\app\schemas\account.py" @'
import uuid
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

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
    profiles.delete_profile(db, user.id)
    consents.delete_all_consents(db, user.id)
'@

W "backend\app\services\profiles.py" @'
from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.models.profile import Profile
from app.repositories import consents, profiles
from app.schemas.account import MeOut, ProfileIn, ProfileOut

DATA_PROCESSING = "data_processing"


def save_profile(db: Session, user: AuthUser, data: ProfileIn) -> Profile:
    if not consents.has_active_consent(db, user.id, DATA_PROCESSING):
        raise AppError(
            "consent_required",
            "Data processing consent is required before saving your profile",
            403,
        )
    return profiles.upsert_profile(db, user.id, data)


def get_profile_or_404(db: Session, user: AuthUser) -> Profile:
    profile = profiles.get_profile(db, user.id)
    if profile is None:
        raise AppError("profile_not_found", "Profile not found", 404)
    return profile


def build_me(db: Session, user: AuthUser) -> MeOut:
    profile = profiles.get_profile(db, user.id)
    return MeOut(
        id=user.id,
        email=user.email,
        profile=ProfileOut.model_validate(profile) if profile else None,
        data_processing_consent=consents.has_active_consent(db, user.id, DATA_PROCESSING),
    )
'@

W "backend\requirements-dev.txt" @'
-r requirements.txt
pytest>=8.0
ruff>=0.6
'@

W "backend\requirements.txt" @'
fastapi>=0.115
uvicorn[standard]>=0.30
sqlalchemy>=2.0
alembic>=1.13
psycopg[binary]>=3.2
pydantic-settings>=2.4
python-dotenv>=1.0
httpx>=0.27
'@

W "backend\ruff.toml" @'
line-length = 100
target-version = "py311"

[lint]
select = ["E", "F", "B"]
# E501: long lines are formatting only. B008: FastAPI's Depends() in defaults is the intended
# pattern. B904: we deliberately replace low-level errors with safe user-facing ones.
ignore = ["E501", "B008", "B904"]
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

W "backend\tests\test_account_api.py" @'
from app.core.config import get_settings
from tests.conftest import CONSENT, USER_B, VALID_PROFILE, make_settings


def give_consent(ctx, granted=True):
    body = dict(CONSENT, granted=granted)
    return ctx.client.post("/api/v1/consents", json=body)


def test_new_user_has_no_profile_and_no_consent(ctx):
    r = ctx.client.get("/api/v1/me")
    assert r.status_code == 200
    body = r.json()
    assert body["profile"] is None
    assert body["data_processing_consent"] is False


def test_profile_requires_consent(ctx):
    r = ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_consent_then_profile_roundtrip(ctx):
    assert give_consent(ctx).status_code == 201
    r = ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    assert r.status_code == 200
    assert r.json()["name"] == "Asha"

    got = ctx.client.get("/api/v1/profile")
    assert got.status_code == 200
    assert got.json()["country"] == "India"

    me = ctx.client.get("/api/v1/me").json()
    assert me["data_processing_consent"] is True
    assert me["profile"]["age"] == 25
    assert me["email"] == "a@example.com"


def test_profile_not_found_before_creation(ctx):
    r = ctx.client.get("/api/v1/profile")
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "profile_not_found"


def test_profile_update_changes_existing_row(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="Asha K", age=26))
    assert r.status_code == 200
    got = ctx.client.get("/api/v1/profile").json()
    assert got["name"] == "Asha K"
    assert got["age"] == 26


def test_name_is_trimmed(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="  Asha  "))
    assert r.json()["name"] == "Asha"


def test_gender_is_optional(ctx):
    give_consent(ctx)
    body = {"name": "Asha", "age": 30, "country": "India"}
    r = ctx.client.put("/api/v1/profile", json=body)
    assert r.status_code == 200
    assert r.json()["gender"] is None


def test_under_18_is_rejected(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, age=17))
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "validation_error"


def test_invalid_gender_is_rejected(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, gender="banana"))
    assert r.status_code == 422


def test_empty_name_is_rejected(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="   "))
    assert r.status_code == 422


def test_withdrawing_consent_blocks_further_saves(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    give_consent(ctx, granted=False)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="New"))
    assert r.status_code == 403
    assert ctx.client.get("/api/v1/me").json()["data_processing_consent"] is False


def test_unknown_consent_type_is_rejected(ctx):
    r = ctx.client.post("/api/v1/consents", json={"type": "marketing", "version": "1", "granted": True})
    assert r.status_code == 422


def test_consent_history_is_kept(ctx):
    give_consent(ctx)
    give_consent(ctx, granted=False)
    rows = ctx.client.get("/api/v1/consents").json()
    assert len(rows) == 2
    assert rows[0]["granted"] is False  # newest first


def test_users_cannot_see_each_others_data(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)

    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/profile").status_code == 404
    assert ctx.client.get("/api/v1/consents").json() == []
    me = ctx.client.get("/api/v1/me").json()
    assert me["profile"] is None
    assert me["data_processing_consent"] is False


def test_delete_account_removes_data(ctx, monkeypatch):
    deleted = []
    monkeypatch.setattr(
        "app.services.accounts.delete_auth_user", lambda user_id, settings: deleted.append(user_id)
    )
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)

    r = ctx.client.delete("/api/v1/me")
    assert r.status_code == 200
    assert r.json() == {"status": "deleted"}
    assert len(deleted) == 1
    assert ctx.client.get("/api/v1/profile").status_code == 404
    assert ctx.client.get("/api/v1/consents").json() == []


def test_delete_account_without_service_key_changes_nothing(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    ctx.app.dependency_overrides[get_settings] = lambda: make_settings(supabase_service_role_key=None)

    r = ctx.client.delete("/api/v1/me")
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "account_deletion_not_configured"
    assert ctx.client.get("/api/v1/profile").status_code == 200
'@

W "backend\tests\test_auth.py" @'
import httpx
import pytest

from app.core.auth import verify_token
from app.core.errors import AppError
from tests.conftest import make_settings

USER_ID = "11111111-1111-1111-1111-111111111111"


class FakeResponse:
    def __init__(self, status_code, payload=None):
        self.status_code = status_code
        self._payload = payload

    def json(self):
        if self._payload is None:
            raise ValueError("no json")
        return self._payload


def patch_get(monkeypatch, response=None, error=None):
    calls = []

    def fake_get(url, headers=None, timeout=None):
        calls.append((url, headers))
        if error is not None:
            raise error
        return response

    monkeypatch.setattr("app.core.auth.httpx.get", fake_get)
    return calls


def test_valid_token_returns_user(monkeypatch):
    calls = patch_get(monkeypatch, FakeResponse(200, {"id": USER_ID, "email": "a@b.com"}))
    user = verify_token("tok", make_settings(supabase_url="https://example.supabase.co/"))
    assert str(user.id) == USER_ID
    assert user.email == "a@b.com"
    url, headers = calls[0]
    assert url == "https://example.supabase.co/auth/v1/user"
    assert headers["Authorization"] == "Bearer tok"
    assert headers["apikey"] == "anon"


def test_rejected_token_is_401(monkeypatch):
    patch_get(monkeypatch, FakeResponse(401, {}))
    with pytest.raises(AppError) as exc:
        verify_token("bad", make_settings())
    assert exc.value.code == "invalid_token"
    assert exc.value.status_code == 401


def test_network_error_is_503(monkeypatch):
    patch_get(monkeypatch, error=httpx.ConnectError("boom"))
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings())
    assert exc.value.code == "auth_unavailable"
    assert exc.value.status_code == 503


def test_unexpected_status_is_503(monkeypatch):
    patch_get(monkeypatch, FakeResponse(500, {}))
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings())
    assert exc.value.code == "auth_unavailable"


def test_payload_without_id_is_401(monkeypatch):
    patch_get(monkeypatch, FakeResponse(200, {"email": "a@b.com"}))
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings())
    assert exc.value.code == "invalid_token"


def test_missing_configuration_is_503():
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings(supabase_url=None, supabase_anon_key=None))
    assert exc.value.code == "auth_not_configured"


def test_request_without_token_is_401(raw):
    r = raw.client.get("/api/v1/me")
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "not_authenticated"


def test_request_with_bad_token_is_401(raw, monkeypatch):
    patch_get(monkeypatch, FakeResponse(401, {}))
    r = raw.client.get("/api/v1/me", headers={"Authorization": "Bearer nope"})
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "invalid_token"


def test_request_with_good_token_works(raw, monkeypatch):
    patch_get(monkeypatch, FakeResponse(200, {"id": USER_ID, "email": "a@b.com"}))
    r = raw.client.get("/api/v1/me", headers={"Authorization": "Bearer good"})
    assert r.status_code == 200
    assert r.json()["id"] == USER_ID
    assert r.json()["profile"] is None
'@

W "backend\tests\test_config.py" @'
from app.core.config import Settings, normalize_database_url


def test_normalize_supabase_url():
    assert (
        normalize_database_url("postgresql://u:p@host:5432/db")
        == "postgresql+psycopg://u:p@host:5432/db"
    )


def test_normalize_postgres_scheme():
    assert normalize_database_url("postgres://u:p@h/db") == "postgresql+psycopg://u:p@h/db"


def test_normalize_keeps_existing_driver():
    url = "postgresql+psycopg://u:p@h/db"
    assert normalize_database_url(url) == url


def test_normalize_empty_is_none():
    assert normalize_database_url(None) is None
    assert normalize_database_url("") is None


def test_defaults(monkeypatch):
    for name in (
        "DATABASE_URL",
        "FRONTEND_ORIGIN",
        "ENVIRONMENT",
        "LOG_LEVEL",
        "SUPABASE_URL",
        "SUPABASE_ANON_KEY",
        "SUPABASE_SERVICE_ROLE_KEY",
    ):
        monkeypatch.delenv(name, raising=False)
    s = Settings(_env_file=None)
    assert s.frontend_origin == "http://localhost:3000"
    assert s.database_url is None
    assert s.supabase_url is None
    assert s.supabase_base_url is None


def test_supabase_base_url_strips_trailing_slash():
    s = Settings(_env_file=None, supabase_url="https://x.supabase.co/")
    assert s.supabase_base_url == "https://x.supabase.co"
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
        "where relname in ('profiles', 'consents') and relnamespace = 'public'::regnamespace"
    )
    with get_engine(url).connect() as conn:
        found = {row[0]: row[1] for row in conn.execute(query)}
    assert found == {"profiles": True, "consents": True}
'@

W "documentation\ADR-0002-auth-and-data-access.md" @'
# ADR-0002: Authentication and data access

Status: accepted (Sprint 2)

Authentication: Supabase Auth (email + password). The browser signs up and logs in with
supabase-js and receives an access token.

Token verification: the backend sends the token to Supabase (GET /auth/v1/user) on every
protected request. This works whatever signing algorithm the project uses. Cost: one extra
network call per request. Later optimisation: verify signatures locally with the project's
published public keys (JWKS) and cache results briefly.

Data access: the backend connects to PostgreSQL directly with the database role, so row-level
security does not apply to it. Row-level security is enabled on every table with NO policies, so
nobody can read or write these tables through Supabase's public API. The backend is the only
door, and it filters every query by the authenticated user id.

Consent: saving a profile requires an active "data_processing" consent. Consents are append-only
records (granted true/false), the newest one counts.

Account deletion: the backend deletes the Supabase auth user with the server-only service key,
then removes the user's rows (the foreign keys also cascade).

Known limits (accepted for the MVP): front-end page guards are a convenience only; real protection
is the backend token check. No rate limiting yet. First-time profile creation is not protected
against two simultaneous requests.
'@

W "frontend\.env.local.example" @'
# Copy to .env.local (git-ignored). The setup script writes it for you.
NEXT_PUBLIC_API_URL=http://localhost:8000
NEXT_PUBLIC_SUPABASE_URL=
NEXT_PUBLIC_SUPABASE_ANON_KEY=
'@

W "frontend\app\(app)\onboarding\page.tsx" @'
"use client";

import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass } from "@/components/auth/styles";
import { type Me, getMe, recordConsent, saveProfile } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";

export default function OnboardingPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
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

  return (
    <Shell title="Set up your profile">
      <p className="mb-4 text-sm text-white/60">
        No photos or scans needed. We only ask for the basics.
      </p>
      <ProfileForm
        needsConsent={!me.data_processing_consent}
        submitLabel="Save and continue"
        onSubmit={async (value, consentGiven) => {
          if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
          await saveProfile(token, value);
          router.push("/profile");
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
import { useCallback, useEffect, useState } from "react";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import { type Me, getMe, recordConsent, saveProfile } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";
import { GENDER_OPTIONS } from "@/lib/auth/validation";

export default function ProfilePage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [editing, setEditing] = useState(false);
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
  const genderLabel =
    GENDER_OPTIONS.find((o) => o.value === profile.gender)?.label ?? "Not specified";

  if (editing) {
    return (
      <Shell title="Edit profile">
        <ProfileForm
          initial={profile}
          needsConsent={!me.data_processing_consent}
          submitLabel="Save changes"
          onCancel={() => setEditing(false)}
          onSubmit={async (value, consentGiven) => {
            if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
            await saveProfile(token, value);
            setEditing(false);
            await load();
          }}
        />
      </Shell>
    );
  }

  return (
    <Shell title="Your profile">
      <dl className="space-y-3 text-sm">
        <div className="flex justify-between"><dt className="text-white/60">Name</dt><dd>{profile.name}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Email</dt><dd>{me.email ?? "-"}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Age</dt><dd>{profile.age}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Gender</dt><dd>{genderLabel}</dd></div>
        <div className="flex justify-between"><dt className="text-white/60">Country</dt><dd>{profile.country}</dd></div>
      </dl>
      <div className="mt-6 space-y-3">
        <button className={secondaryButtonClass} onClick={() => setEditing(true)}>Edit profile</button>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}
'@

W "frontend\app\(app)\settings\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, inputClass, secondaryButtonClass } from "@/components/auth/styles";
import { deleteAccount } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";
import { getSupabase } from "@/lib/supabase/client";

export default function SettingsPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [confirmText, setConfirmText] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const token = session?.access_token;

  async function logout() {
    await getSupabase().auth.signOut();
    router.push("/");
  }

  async function removeAccount() {
    if (!token) return;
    setError(null);
    setBusy(true);
    try {
      await deleteAccount(token);
      await getSupabase().auth.signOut();
      router.push("/");
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }

  if (sessionError) {
    return (
      <Shell title="Settings">
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session) {
    return (
      <Shell title="Settings">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  return (
    <Shell title="Settings">
      {error && <div className={errorClass}>{error}</div>}
      <p className="mb-4 text-sm text-white/60">Signed in as {session.user.email}</p>
      <div className="space-y-3">
        <button className={secondaryButtonClass} onClick={logout}>Log out</button>
        <Link href="/profile" className={`${secondaryButtonClass} block text-center`}>Back to profile</Link>
      </div>

      <div className="mt-8 rounded-md border border-red-400/30 p-4">
        <h2 className="text-sm font-semibold text-red-300">Delete account</h2>
        <p className="mt-1 text-xs text-white/60">
          This permanently deletes your login, profile and consent records. It cannot be undone.
          Type DELETE to confirm.
        </p>
        <input className={`${inputClass} mt-3`} value={confirmText} onChange={(e) => setConfirmText(e.target.value)} />
        <button
          className="mt-3 w-full rounded-md bg-red-500 px-4 py-2.5 text-sm font-medium text-white disabled:opacity-40"
          disabled={busy || confirmText !== "DELETE"}
          onClick={removeAccount}
        >
          {busy ? "Deleting..." : "Delete my account"}
        </button>
      </div>
    </Shell>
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
      router.push(me.profile ? "/profile" : "/onboarding");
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

W "frontend\app\(auth)\register\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { type FormEvent, useState } from "react";
import Shell from "@/components/auth/Shell";
import { buttonClass, errorClass, inputClass, labelClass, noticeClass } from "@/components/auth/styles";
import { validateEmail, validatePassword } from "@/lib/auth/validation";
import { getSupabase } from "@/lib/supabase/client";

export default function RegisterPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setNotice(null);
    if (!validateEmail(email)) return setError("Enter a valid email address.");
    const passwordProblem = validatePassword(password);
    if (passwordProblem) return setError(passwordProblem);
    if (password !== confirm) return setError("Passwords do not match.");

    setBusy(true);
    try {
      const { data, error: signUpError } = await getSupabase().auth.signUp({
        email: email.trim(),
        password,
      });
      if (signUpError) {
        setError(signUpError.message);
      } else if (data.session) {
        router.push("/onboarding");
      } else {
        setNotice("Check your email to confirm your account, then log in.");
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : "Something went wrong.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <Shell title="Create account">
      {error && <div className={errorClass}>{error}</div>}
      {notice && <div className={noticeClass}>{notice}</div>}
      <form onSubmit={handleSubmit} className="space-y-4" noValidate>
        <div>
          <label className={labelClass} htmlFor="email">Email</label>
          <input id="email" type="email" autoComplete="email" className={inputClass} value={email} onChange={(e) => setEmail(e.target.value)} />
        </div>
        <div>
          <label className={labelClass} htmlFor="password">Password (8+ characters)</label>
          <input id="password" type="password" autoComplete="new-password" className={inputClass} value={password} onChange={(e) => setPassword(e.target.value)} />
        </div>
        <div>
          <label className={labelClass} htmlFor="confirm">Confirm password</label>
          <input id="confirm" type="password" autoComplete="new-password" className={inputClass} value={confirm} onChange={(e) => setConfirm(e.target.value)} />
        </div>
        <button type="submit" className={buttonClass} disabled={busy}>
          {busy ? "Creating..." : "Create account"}
        </button>
      </form>
      <p className="mt-4 text-sm text-white/60">
        Already registered? <Link href="/login" className="underline">Log in</Link>
      </p>
    </Shell>
  );
}
'@

W "frontend\app\(marketing)\page.tsx" @'
import Link from "next/link";

export default function Landing() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-[#0b0f1a] px-6 text-center text-white">
      <h1 className="max-w-2xl text-4xl font-semibold tracking-tight sm:text-5xl">
        Your digital twin. Your style. No photos needed.
      </h1>
      <p className="mt-4 max-w-xl text-white/60">
        Build a 3D avatar from your own measurements, then get fashion and skincare guidance
        shaped around you.
      </p>
      <div className="mt-8 flex flex-wrap justify-center gap-3">
        <Link href="/register" className="rounded-md bg-white px-5 py-2.5 text-sm font-medium text-black">
          Create account
        </Link>
        <Link href="/login" className="rounded-md border border-white/20 px-5 py-2.5 text-sm">
          Log in
        </Link>
        <Link href="/studio" className="rounded-md border border-white/20 px-5 py-2.5 text-sm">
          Try the studio
        </Link>
      </div>
      <p className="mt-10 text-xs text-white/40">Early development build</p>
    </main>
  );
}
'@

W "frontend\components\auth\ProfileForm.tsx" @'
"use client";

import { type FormEvent, useState } from "react";
import type { Profile, ProfileInput } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { GENDER_OPTIONS, type ProfileErrors, parseProfile } from "@/lib/auth/validation";
import {
  buttonClass,
  errorClass,
  inputClass,
  labelClass,
  secondaryButtonClass,
} from "./styles";

interface Props {
  initial?: Profile | null;
  needsConsent: boolean;
  submitLabel: string;
  onSubmit: (value: ProfileInput, consentGiven: boolean) => Promise<void>;
  onCancel?: () => void;
}

export default function ProfileForm({ initial, needsConsent, submitLabel, onSubmit, onCancel }: Props) {
  const [name, setName] = useState(initial?.name ?? "");
  const [age, setAge] = useState(initial ? String(initial.age) : "");
  const [gender, setGender] = useState(initial?.gender ?? "");
  const [country, setCountry] = useState(initial?.country ?? "");
  const [consent, setConsent] = useState(false);
  const [errors, setErrors] = useState<ProfileErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    const parsed = parseProfile({ name, age, gender, country });
    if (!parsed.ok) {
      setErrors(parsed.errors);
      return;
    }
    setErrors({});
    if (needsConsent && !consent) {
      setFormError("Please tick the consent box to continue.");
      return;
    }
    setBusy(true);
    try {
      await onSubmit(parsed.value, consent);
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
        <label className={labelClass} htmlFor="name">Name</label>
        <input id="name" className={inputClass} value={name} onChange={(e) => setName(e.target.value)} />
        {errors.name && <p className="mt-1 text-xs text-red-300">{errors.name}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="age">Age</label>
        <input id="age" inputMode="numeric" className={inputClass} value={age} onChange={(e) => setAge(e.target.value)} />
        {errors.age && <p className="mt-1 text-xs text-red-300">{errors.age}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="gender">Gender (optional)</label>
        <select id="gender" className={inputClass} value={gender} onChange={(e) => setGender(e.target.value)}>
          <option value="">Not specified</option>
          {GENDER_OPTIONS.map((o) => (
            <option key={o.value} value={o.value}>{o.label}</option>
          ))}
        </select>
        {errors.gender && <p className="mt-1 text-xs text-red-300">{errors.gender}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="country">Country</label>
        <input id="country" className={inputClass} value={country} onChange={(e) => setCountry(e.target.value)} />
        {errors.country && <p className="mt-1 text-xs text-red-300">{errors.country}</p>}
      </div>

      {needsConsent && (
        <label className="flex items-start gap-2 text-sm text-white/80">
          <input type="checkbox" className="mt-1" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
          <span>
            I agree that my profile details are stored and processed to personalise my styling
            experience. I can delete my account and data at any time in Settings.
          </span>
        </label>
      )}

      <button type="submit" className={buttonClass} disabled={busy}>
        {busy ? "Saving..." : submitLabel}
      </button>
      {onCancel && (
        <button type="button" className={secondaryButtonClass} onClick={onCancel} disabled={busy}>
          Cancel
        </button>
      )}
    </form>
  );
}
'@

W "frontend\components\auth\Shell.tsx" @'
import type { ReactNode } from "react";

export default function Shell({ title, children }: { title: string; children: ReactNode }) {
  return (
    <main className="flex min-h-screen items-center justify-center bg-[#0b0f1a] px-4 text-white">
      <div className="w-full max-w-md rounded-xl border border-white/10 bg-[#0f1424] p-6">
        <h1 className="mb-4 text-xl font-semibold">{title}</h1>
        {children}
      </div>
    </main>
  );
}
'@

W "frontend\components\auth\styles.ts" @'
export const inputClass =
  "w-full rounded-md border border-white/15 bg-[#0b0f1a] px-3 py-2 text-sm text-white outline-none focus:border-white/50";
export const labelClass = "mb-1 block text-sm text-white/70";
export const buttonClass =
  "w-full rounded-md bg-white px-4 py-2.5 text-sm font-medium text-black disabled:opacity-50";
export const secondaryButtonClass =
  "w-full rounded-md border border-white/20 px-4 py-2.5 text-sm text-white disabled:opacity-50";
export const errorClass = "mb-3 rounded-md bg-red-500/15 px-3 py-2 text-sm text-red-300";
export const noticeClass = "mb-3 rounded-md bg-emerald-500/15 px-3 py-2 text-sm text-emerald-300";
'@

W "frontend\lib\api\account.test.ts" @'
import { afterEach, describe, expect, it, vi } from "vitest";
import { deleteAccount, getMe, recordConsent, saveProfile } from "./account";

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
    await expect(saveProfile("tok", { name: "A", age: 20, gender: null, country: "IN" })).rejects.toMatchObject({
      status: 403,
      code: "consent_required",
    });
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

export interface Me {
  id: string;
  email: string | null;
  profile: Profile | null;
  data_processing_consent: boolean;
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

export const recordConsent = (token: string, granted: boolean) =>
  apiFetch<unknown>("/consents", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify({ type: "data_processing", version: CONSENT_VERSION, granted }),
  });

export const deleteAccount = (token: string) =>
  apiFetch<{ status: string }>("/me", { method: "DELETE", headers: authHeaders(token) });
'@

W "frontend\lib\api\errors.ts" @'
import { ApiError } from "./client";

export function errorMessage(e: unknown): string {
  if (e instanceof ApiError) {
    return e.code === "network_error" ? "Cannot reach the server. Is the backend running?" : e.message;
  }
  if (e instanceof Error) return e.message;
  return "Something went wrong.";
}
'@

W "frontend\lib\auth\useSession.ts" @'
"use client";

import type { Session } from "@supabase/supabase-js";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { getSupabase } from "../supabase/client";

export function useSession() {
  const [session, setSession] = useState<Session | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let unsubscribe: (() => void) | undefined;
    try {
      const supabase = getSupabase();
      supabase.auth.getSession().then(({ data }) => {
        setSession(data.session);
        setLoading(false);
      });
      const { data } = supabase.auth.onAuthStateChange((_event, next) => {
        setSession(next);
        setLoading(false);
      });
      unsubscribe = () => data.subscription.unsubscribe();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not start the session.");
      setLoading(false);
    }
    return () => unsubscribe?.();
  }, []);

  return { session, loading, error };
}

// Convenience page guard. Real protection is the backend checking the token on every request.
export function useRequireSession() {
  const router = useRouter();
  const state = useSession();
  useEffect(() => {
    if (!state.loading && !state.session && !state.error) router.replace("/login");
  }, [state.loading, state.session, state.error, router]);
  return state;
}
'@

W "frontend\lib\auth\validation.test.ts" @'
import { describe, expect, it } from "vitest";
import { parseProfile, validateEmail, validatePassword } from "./validation";

const good = { name: " Asha ", age: "25", gender: "female", country: "India" };

describe("validation", () => {
  it("accepts a normal email and rejects a broken one", () => {
    expect(validateEmail("a@b.com")).toBe(true);
    expect(validateEmail("not-an-email")).toBe(false);
  });

  it("requires passwords of at least 8 characters", () => {
    expect(validatePassword("short")).not.toBeNull();
    expect(validatePassword("longenough")).toBeNull();
  });

  it("parses a valid profile and trims text", () => {
    const r = parseProfile(good);
    expect(r).toEqual({
      ok: true,
      value: { name: "Asha", age: 25, gender: "female", country: "India" },
    });
  });

  it("treats gender as optional", () => {
    const r = parseProfile({ ...good, gender: "" });
    expect(r.ok && r.value.gender).toBeNull();
  });

  it("rejects under-18 and non-integer ages", () => {
    expect(parseProfile({ ...good, age: "17" }).ok).toBe(false);
    expect(parseProfile({ ...good, age: "25.5" }).ok).toBe(false);
    expect(parseProfile({ ...good, age: "" }).ok).toBe(false);
  });

  it("rejects empty name, short country and unknown gender", () => {
    const r = parseProfile({ name: "  ", age: "30", gender: "x", country: "I" });
    expect(r.ok).toBe(false);
    if (!r.ok) {
      expect(Object.keys(r.errors).sort()).toEqual(["country", "gender", "name"]);
    }
  });
});
'@

W "frontend\lib\auth\validation.ts" @'
import type { Gender, ProfileInput } from "../api/account";

export const MIN_AGE = 18;
export const MAX_AGE = 120;

export const GENDER_OPTIONS: { value: Gender; label: string }[] = [
  { value: "female", label: "Female" },
  { value: "male", label: "Male" },
  { value: "other", label: "Other" },
  { value: "prefer_not_to_say", label: "Prefer not to say" },
];

export function validateEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

export function validatePassword(password: string): string | null {
  if (password.length < 8) return "Password must be at least 8 characters.";
  return null;
}

export interface ProfileFormValues {
  name: string;
  age: string;
  gender: string;
  country: string;
}

export type ProfileErrors = Partial<Record<keyof ProfileFormValues, string>>;

export type ParseResult =
  | { ok: true; value: ProfileInput }
  | { ok: false; errors: ProfileErrors };

export function parseProfile(values: ProfileFormValues): ParseResult {
  const errors: ProfileErrors = {};

  const name = values.name.trim();
  if (name.length < 1 || name.length > 80) errors.name = "Enter your name (1-80 characters).";

  const ageText = values.age.trim();
  const age = Number(ageText);
  if (ageText === "" || !Number.isInteger(age) || age < MIN_AGE || age > MAX_AGE) {
    errors.age = `Age must be a whole number from ${MIN_AGE} to ${MAX_AGE}.`;
  }

  const country = values.country.trim();
  if (country.length < 2 || country.length > 60) {
    errors.country = "Enter your country (2-60 characters).";
  }

  let gender: Gender | null = null;
  if (values.gender !== "") {
    const match = GENDER_OPTIONS.find((o) => o.value === values.gender);
    if (!match) errors.gender = "Choose a valid option.";
    else gender = match.value;
  }

  if (Object.keys(errors).length > 0) return { ok: false, errors };
  return { ok: true, value: { name, age, gender, country } };
}
'@

W "frontend\lib\supabase\client.ts" @'
import { createClient, type SupabaseClient } from "@supabase/supabase-js";

let client: SupabaseClient | null = null;

export function getSupabase(): SupabaseClient {
  if (client) return client;
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !key) {
    throw new Error(
      "Supabase is not configured. Set NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_ANON_KEY " +
        "in frontend/.env.local, then restart npm run dev.",
    );
  }
  client = createClient(url, key);
  return client;
}
'@

# ---------------- settings (.env) ----------------
Write-Host "[2/7] Checking Supabase settings in .env..." -ForegroundColor Cyan
if (-not (Test-Path (Join-Path $root ".env"))) { Copy-Item (Join-Path $root ".env.example") (Join-Path $root ".env") }

if (-not (Get-EnvValue "SUPABASE_URL")) {
  $v = Read-Host "Supabase project URL (like https://xxxx.supabase.co)"
  if ($v) { Set-EnvValue "SUPABASE_URL" $v.Trim() }
}
if (-not (Get-EnvValue "SUPABASE_ANON_KEY")) {
  Write-Host "Supabase dashboard > Project Settings > API Keys > copy the PUBLISHABLE (anon) key. It is safe to paste here." -ForegroundColor Yellow
  $v = Read-Host "Publishable (anon) key"
  if ($v) { Set-EnvValue "SUPABASE_ANON_KEY" $v.Trim() }
}
if (-not (Get-EnvValue "SUPABASE_SERVICE_ROLE_KEY")) {
  Write-Host "Optional: the SECRET (service role) key, used only to delete accounts. Press Enter to skip. Never share it." -ForegroundColor Yellow
  $sec = Read-Host "Secret key (hidden)" -AsSecureString
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
  if ($plain) { Set-EnvValue "SUPABASE_SERVICE_ROLE_KEY" $plain.Trim() }
}

$supUrl = Get-EnvValue "SUPABASE_URL"
$supAnon = Get-EnvValue "SUPABASE_ANON_KEY"
if (-not $supUrl -or -not $supAnon) { Write-Host "WARNING: SUPABASE_URL or SUPABASE_ANON_KEY is empty. Login will not work until both are set in .env and frontend\.env.local." -ForegroundColor Yellow }

$envLocal = "NEXT_PUBLIC_API_URL=http://localhost:8000`nNEXT_PUBLIC_SUPABASE_URL=" + $supUrl + "`nNEXT_PUBLIC_SUPABASE_ANON_KEY=" + $supAnon + "`n"
W "frontend\.env.local" $envLocal

# ---------------- frontend libraries ----------------
Write-Host "[3/7] Installing frontend library (@supabase/supabase-js)..." -ForegroundColor Cyan
Push-Location (Join-Path $root "frontend")
& npm.cmd install @supabase/supabase-js
if ($LASTEXITCODE -ne 0) { Pop-Location; throw "npm install failed" }
Pop-Location

# ---------------- backend libraries ----------------
Write-Host "[4/7] Installing backend libraries (pip)..." -ForegroundColor Cyan
Push-Location (Join-Path $root "backend")
if (-not (Test-Path ".venv")) { python -m venv .venv }
& .\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
if ($LASTEXITCODE -ne 0) { Pop-Location; throw "pip install failed" }

# ---------------- database tables ----------------
Write-Host "[5/7] Creating database tables (alembic upgrade head)..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m alembic upgrade head
$migrationOk = ($LASTEXITCODE -eq 0)

Write-Host "[6/7] Running backend tests..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m pytest
$backendOk = ($LASTEXITCODE -eq 0)

$rlsOk = $false
if ($migrationOk) {
  Write-Host "Checking tables and row-level security in the real database..." -ForegroundColor Cyan
  $env:RUN_DB_TESTS = "1"
  & .\.venv\Scripts\python.exe -m pytest tests/test_db_integration.py
  $rlsOk = ($LASTEXITCODE -eq 0)
  Remove-Item Env:RUN_DB_TESTS -ErrorAction SilentlyContinue
}
Pop-Location

Write-Host "[7/7] Running frontend tests..." -ForegroundColor Cyan
Push-Location (Join-Path $root "frontend")
& npm.cmd test
$frontendOk = ($LASTEXITCODE -eq 0)
Pop-Location

function Show($label, $ok) { Write-Host ($label + ": " + $(if ($ok) { "PASSED" } else { "FAILED" })) }
Write-Host ""
Write-Host "================ RESULT ================" -ForegroundColor Cyan
Show "Database migration       " $migrationOk
Show "Tables + RLS in database " $rlsOk
Show "Backend tests            " $backendOk
Show "Frontend tests           " $frontendOk
Write-Host ""
Write-Host "NEXT STEPS" -ForegroundColor Yellow
Write-Host "1. Supabase dashboard > Authentication > Sign In / Providers > Email:"
Write-Host "   turn OFF 'Confirm email' for development (so sign-up logs you in at once)."
Write-Host "2. Terminal A:  cd backend ; .venv\Scripts\Activate.ps1 ; uvicorn app.main:app --reload"
Write-Host "3. Terminal B:  cd frontend ; npm run dev"
Write-Host "4. Open http://localhost:3000 -> Create account -> onboarding -> profile -> settings."
Write-Host "5. Then: git add . ; git commit -m 'feat: sprint 2 auth and profile' ; git push"
