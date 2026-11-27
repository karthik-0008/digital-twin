# =====================================================================
# setup-sprint0-and-1.ps1
# Creates ALL files for Sprint 0 (avatar prototype) and Sprint 1 (project setup),
# installs the libraries, runs the tests.
#
# HOW TO RUN (PowerShell, from the project root = the folder that contains "frontend"):
#   powershell -ExecutionPolicy Bypass -File .\setup-sprint0-and-1.ps1
# It is safe to run again: files are overwritten, .env is never overwritten.
# =====================================================================
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
Write-Host "Project root: $root" -ForegroundColor Cyan

function W($p, $c) {
  $full = Join-Path $root $p
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding $false))
}

Write-Host "[1/6] Writing project files..." -ForegroundColor Cyan
W ".env.example" @'
# Copy to .env (project root) and fill in real values. NEVER commit .env.
ENVIRONMENT=development
LOG_LEVEL=INFO
FRONTEND_ORIGIN=http://localhost:3000
# Supabase: Connect > Session pooler connection string
DATABASE_URL=postgresql://USER:PASSWORD@HOST:5432/postgres
SUPABASE_URL=
SUPABASE_JWT_SECRET=
'@

W ".github\workflows\ci.yml" @'
name: CI

on:
  push:
  pull_request:

jobs:
  backend:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: backend
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: "3.11"
          cache: pip
          cache-dependency-path: backend/requirements-dev.txt
      - run: pip install -r requirements-dev.txt
      - run: ruff check .
      - run: python -m pytest

  frontend:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: frontend
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 20
          cache: npm
          cache-dependency-path: frontend/package-lock.json
      - run: npm ci
      - run: npm test
'@

W ".gitignore" @'
# secrets
.env
.env.local
*.pem

# python
.venv/
__pycache__/
*.pyc
.pytest_cache/
.ruff_cache/

# node / next
node_modules/
.next/
out/
coverage/

# os / editor
.DS_Store
Thumbs.db
'@

W "README.md" @'
# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (backend skeleton, health checks, migrations tool, CI, frontend structure)
- Planned, not implemented: auth, profiles, avatar saving, recommendations, try-on, shopping

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.
'@

W "backend\alembic.ini" @'
[alembic]
script_location = alembic
prepend_sys_path = .

[loggers]
keys = root,sqlalchemy,alembic

[handlers]
keys = console

[formatters]
keys = generic

[logger_root]
level = WARNING
handlers = console
qualname =

[logger_sqlalchemy]
level = WARNING
handlers =
qualname = sqlalchemy.engine

[logger_alembic]
level = INFO
handlers =
qualname = alembic

[handler_console]
class = StreamHandler
args = (sys.stderr,)
level = NOTSET
formatter = generic

[formatter_generic]
format = %(levelname)-5.5s [%(name)s] %(message)s
datefmt = %H:%M:%S
'@

W "backend\alembic\env.py" @'
from logging.config import fileConfig

from alembic import context
from sqlalchemy import engine_from_config, pool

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

W "backend\alembic\script.py.mako" @'
"""${message}

Revision ID: ${up_revision}
Revises: ${down_revision | comma,n}
Create Date: ${create_date}
"""
from alembic import op
import sqlalchemy as sa
${imports if imports else ""}

revision = ${repr(up_revision)}
down_revision = ${repr(down_revision)}
branch_labels = ${repr(branch_labels)}
depends_on = ${repr(depends_on)}


def upgrade() -> None:
    ${upgrades if upgrades else "pass"}


def downgrade() -> None:
    ${downgrades if downgrades else "pass"}
'@

W "backend\alembic\versions\.gitkeep" ""
W "backend\app\__init__.py" ""
W "backend\app\api\__init__.py" ""
W "backend\app\api\v1\__init__.py" ""
W "backend\app\api\v1\health.py" @'
import logging

from fastapi import APIRouter, Depends

from app.core.config import Settings, get_settings
from app.core.errors import AppError
from app.db.session import check_connection

logger = logging.getLogger("app.health")
router = APIRouter(tags=["health"])


@router.get("/health")
def health():
    return {"status": "ok"}


@router.get("/health/db")
def health_db(settings: Settings = Depends(get_settings)):
    url = settings.sqlalchemy_url
    if not url:
        raise AppError("database_not_configured", "DATABASE_URL is not set", 503)
    try:
        check_connection(url)
    except Exception:
        logger.exception("Database check failed")
        raise AppError("database_unavailable", "Could not connect to the database", 503)
    return {"status": "ok", "database": "ok"}
'@

W "backend\app\api\v1\router.py" @'
from fastapi import APIRouter

from app.api.v1 import health

api_router = APIRouter()
api_router.include_router(health.router)
'@

W "backend\app\core\__init__.py" ""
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

    @property
    def sqlalchemy_url(self) -> str | None:
        return normalize_database_url(self.database_url)


@lru_cache
def get_settings() -> Settings:
    return Settings()
'@

W "backend\app\core\errors.py" @'
import logging
from typing import Any

from fastapi import FastAPI, Request
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException

logger = logging.getLogger("app.errors")


class AppError(Exception):
    """Expected, user-facing error with a stable machine-readable code."""

    def __init__(
        self, code: str, message: str, status_code: int = 400, details: Any = None
    ) -> None:
        super().__init__(message)
        self.code = code
        self.message = message
        self.status_code = status_code
        self.details = details


def _response(request: Request, status: int, code: str, message: str, details: Any = None):
    return JSONResponse(
        status_code=status,
        content={
            "error": {
                "code": code,
                "message": message,
                "details": details,
                "request_id": getattr(request.state, "request_id", None),
            }
        },
    )


def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def app_error_handler(request: Request, exc: AppError):
        return _response(request, exc.status_code, exc.code, exc.message, exc.details)

    @app.exception_handler(StarletteHTTPException)
    async def http_error_handler(request: Request, exc: StarletteHTTPException):
        return _response(request, exc.status_code, "http_error", str(exc.detail))

    @app.exception_handler(RequestValidationError)
    async def validation_error_handler(request: Request, exc: RequestValidationError):
        return _response(
            request, 422, "validation_error", "Invalid request", jsonable_encoder(exc.errors())
        )

    @app.exception_handler(Exception)
    async def unhandled_error_handler(request: Request, exc: Exception):
        logger.exception("Unhandled error")
        return _response(request, 500, "internal_error", "Something went wrong")
'@

W "backend\app\core\logging.py" @'
import logging


def configure_logging(level: str = "INFO") -> None:
    # Never log personal data (measurements, emails, tokens).
    logging.basicConfig(
        level=getattr(logging, level.upper(), logging.INFO),
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
'@

W "backend\app\db\__init__.py" ""
W "backend\app\db\base.py" @'
from sqlalchemy.orm import DeclarativeBase


class Base(DeclarativeBase):
    """All ORM models inherit from this (Sprint 2 onwards)."""
'@

W "backend\app\db\session.py" @'
from functools import lru_cache

from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine


@lru_cache
def get_engine(url: str) -> Engine:
    return create_engine(url, pool_pre_ping=True)


def check_connection(url: str) -> None:
    with get_engine(url).connect() as conn:
        conn.execute(text("select 1"))
'@

W "backend\app\main.py" @'
import re
import uuid

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1.router import api_router
from app.core.config import Settings, get_settings
from app.core.errors import register_error_handlers
from app.core.logging import configure_logging

_REQUEST_ID_RE = re.compile(r"^[A-Za-z0-9_-]{1,64}$")


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or get_settings()
    configure_logging(settings.log_level)

    app = FastAPI(title="Digital Twin API", version="0.1.0")

    app.add_middleware(
        CORSMiddleware,
        allow_origins=[settings.frontend_origin],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.middleware("http")
    async def request_id_middleware(request: Request, call_next):
        incoming = request.headers.get("x-request-id", "")
        request_id = incoming if _REQUEST_ID_RE.match(incoming) else uuid.uuid4().hex
        request.state.request_id = request_id
        response = await call_next(request)
        response.headers["X-Request-ID"] = request_id
        return response

    register_error_handlers(app)
    app.include_router(api_router, prefix="/api/v1")

    @app.get("/health", include_in_schema=False)
    def legacy_health():
        # Kept so the Phase 3 check at /health keeps working.
        return {"status": "ok"}

    return app


app = create_app()
'@

W "backend\app\models\__init__.py" @'
"""Database models (added from Sprint 2 onwards)."""
'@

W "backend\app\repositories\__init__.py" @'
"""Database access layer."""
'@

W "backend\app\schemas\__init__.py" @'
"""Pydantic request/response schemas."""
'@

W "backend\app\services\__init__.py" @'
"""Business logic per module."""
'@

W "backend\pytest.ini" @'
[pytest]
pythonpath = .
testpaths = tests
'@

W "backend\requirements-dev.txt" @'
-r requirements.txt
pytest>=8.0
httpx>=0.27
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
'@

W "backend\ruff.toml" @'
line-length = 100
target-version = "py311"

[lint]
select = ["E", "F", "I", "B"]
'@

W "backend\tests\__init__.py" ""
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


def test_defaults():
    s = Settings(_env_file=None)
    assert s.frontend_origin == "http://localhost:3000"
    assert s.database_url is None
'@

W "backend\tests\test_health.py" @'
from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.main import create_app


def make_client(database_url: str | None = None) -> TestClient:
    app = create_app(Settings(_env_file=None, database_url=database_url))
    app.dependency_overrides[get_settings] = lambda: Settings(
        _env_file=None, database_url=database_url
    )
    return TestClient(app)


def test_health_ok():
    r = make_client().get("/api/v1/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_legacy_health_still_works():
    r = make_client().get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_request_id_header_is_returned():
    r = make_client().get("/api/v1/health")
    assert len(r.headers["x-request-id"]) > 0


def test_valid_incoming_request_id_is_kept():
    r = make_client().get("/api/v1/health", headers={"X-Request-ID": "abc-123"})
    assert r.headers["x-request-id"] == "abc-123"


def test_invalid_incoming_request_id_is_replaced():
    r = make_client().get("/api/v1/health", headers={"X-Request-ID": "bad id!"})
    assert r.headers["x-request-id"] != "bad id!"


def test_unknown_route_uses_standard_error_format():
    r = make_client().get("/api/v1/nope")
    body = r.json()
    assert r.status_code == 404
    assert body["error"]["code"] == "http_error"
    assert body["error"]["request_id"] == r.headers["x-request-id"]


def test_db_health_without_database_url_returns_503():
    r = make_client(database_url=None).get("/api/v1/health/db")
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "database_not_configured"


def test_db_health_with_unreachable_database_returns_503_without_leaking_details():
    r = make_client(
        database_url="postgresql://user:secret@127.0.0.1:1/none?connect_timeout=1"
    ).get("/api/v1/health/db")
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "database_unavailable"
    assert "secret" not in r.text
'@

W "documentation\ADR-0001-modular-monolith.md" @'
# ADR-0001: Modular monolith

Status: accepted (Phase 2 design)

Decision: one FastAPI backend with separated modules (profile, avatar, recommendation,
skincare, try-on, shopping), one Next.js frontend, one PostgreSQL database.

Why: simplest to build, test and deploy for a small team. Modules talk through service
interfaces so any of them can be split into its own service later.

Consequence: layering is router -> service -> repository. Routers never touch the database directly.
'@

W "frontend\.env.local.example" @'
# Copy to .env.local (git-ignored)
NEXT_PUBLIC_API_URL=http://localhost:8000
'@

W "frontend\.prettierrc" @'
{
  "semi": true,
  "singleQuote": false,
  "printWidth": 100,
  "trailingComma": "all"
}
'@

W "frontend\app\(app)\studio\page.tsx" @'
import AvatarCanvas from "@/components/avatar/AvatarCanvas";
import ControlPanel from "@/components/avatar/ControlPanel";

export default function StudioPage() {
  return (
    <main className="flex h-screen w-screen">
      <ControlPanel />
      <div className="flex-1">
        <AvatarCanvas />
      </div>
    </main>
  );
}
'@

W "frontend\app\(auth)\login\page.tsx" @'
import Link from "next/link";

export default function LoginPage() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-[#0b0f1a] text-white">
      <h1 className="text-2xl font-semibold">Log in</h1>
      <p className="mt-2 text-sm text-white/60">
        Not available yet. Authentication is planned for Sprint 2.
      </p>
      <Link href="/" className="mt-6 text-sm underline">
        Back to home
      </Link>
    </main>
  );
}
'@

W "frontend\app\(auth)\register\page.tsx" @'
import Link from "next/link";

export default function RegisterPage() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-[#0b0f1a] text-white">
      <h1 className="text-2xl font-semibold">Create account</h1>
      <p className="mt-2 text-sm text-white/60">
        Not available yet. Authentication is planned for Sprint 2.
      </p>
      <Link href="/" className="mt-6 text-sm underline">
        Back to home
      </Link>
    </main>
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
      <div className="mt-8 flex gap-3">
        <Link href="/studio" className="rounded-md bg-white px-5 py-2.5 text-sm font-medium text-black">
          Open the studio
        </Link>
        <Link href="/login" className="rounded-md border border-white/20 px-5 py-2.5 text-sm">
          Log in
        </Link>
      </div>
      <p className="mt-10 text-xs text-white/40">Early development build</p>
    </main>
  );
}
'@

W "frontend\app\globals.css" @'
@import "tailwindcss";

html,
body {
  margin: 0;
  background: #0b0f1a;
}
'@

W "frontend\app\layout.tsx" @'
import "./globals.css";
import type { ReactNode } from "react";

export const metadata = {
  title: "Digital Twin Studio",
  description: "Personal digital twin and lifestyle styling platform",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
'@

W "frontend\components\avatar\AvatarCanvas.tsx" @'
"use client";
import { Canvas, useThree } from "@react-three/fiber";
import { OrbitControls } from "@react-three/drei";
import { useEffect, useMemo, useRef } from "react";
import type { OrbitControls as OrbitControlsImpl } from "three-stdlib";
import { useAvatarStore } from "@/lib/state/avatarStore";
import {
  computeLayout,
  createBodyGeometry,
  updateBodyGeometry,
} from "@/lib/avatar/bodyGeometry";

function Body() {
  const body = useAvatarStore((s) => s.params.body);
  const skin = useAvatarStore((s) => s.params.appearance.skin_tone);

  const geo = useMemo(() => {
    const g = createBodyGeometry();
    updateBodyGeometry(g, useAvatarStore.getState().params.body);
    return g;
  }, []);

  useEffect(() => {
    updateBodyGeometry(geo, body);
  }, [geo, body]);

  useEffect(() => () => geo.dispose(), [geo]);

  const L = computeLayout(body);
  const legR = L.hip.a * 0.48;
  const legLen = L.hipY;
  const armR = 0.038 * L.s;
  const armLen = 0.34 * L.H * (0.8 + 0.4 * L.p.arm_ratio);
  const headRy = 0.065 * L.H;
  const headY = L.neckBaseY + 0.02 * L.H + headRy;

  return (
    <group>
      <mesh geometry={geo}>
        <meshStandardMaterial color={skin} side={2} />
      </mesh>

      {[-1, 1].map((side) => (
        <mesh key={`leg${side}`} position={[side * legR, legLen / 2, 0]}>
          <capsuleGeometry args={[legR, Math.max(0.01, legLen - 2 * legR), 6, 16]} />
          <meshStandardMaterial color={skin} />
        </mesh>
      ))}

      {[-1, 1].map((side) => (
        <mesh
          key={`arm${side}`}
          position={[side * (L.sh.a + armR), L.shY - armLen / 2 - 0.01, 0]}
        >
          <capsuleGeometry args={[armR, Math.max(0.01, armLen - 2 * armR), 6, 12]} />
          <meshStandardMaterial color={skin} />
        </mesh>
      ))}

      <mesh position={[0, L.neckBaseY + 0.01 * L.H, 0]}>
        <cylinderGeometry args={[L.neck.a, L.neck.a, 0.04 * L.H, 16]} />
        <meshStandardMaterial color={skin} />
      </mesh>

      <mesh position={[0, headY, 0]} scale={[0.85, 1, 0.95]}>
        <sphereGeometry args={[headRy, 24, 24]} />
        <meshStandardMaterial color={skin} />
      </mesh>
    </group>
  );
}

function CameraRig() {
  const view = useAvatarStore((s) => s.view);
  const height = useAvatarStore((s) => s.params.body.height_cm) / 100;
  const { camera } = useThree();
  const controls = useRef<OrbitControlsImpl>(null);

  useEffect(() => {
    const d = 3.2;
    const y = height * 0.55;
    const pos: Record<string, [number, number, number]> = {
      front: [0, y, d],
      side: [d, y, 0],
      back: [0, y, -d],
    };
    camera.position.set(...pos[view]);
    controls.current?.target.set(0, height * 0.5, 0);
    controls.current?.update();
  }, [view, height, camera]);

  return (
    <OrbitControls
      ref={controls}
      makeDefault
      enablePan={false}
      minDistance={1.5}
      maxDistance={6}
      target={[0, height * 0.5, 0]}
    />
  );
}

export default function AvatarCanvas() {
  return (
    <Canvas dpr={[1, 1.5]} camera={{ fov: 40, position: [0, 1, 3.2] }}>
      <color attach="background" args={["#0b0f1a"]} />
      <ambientLight intensity={0.7} />
      <directionalLight position={[3, 4, 3]} intensity={1.1} />
      <directionalLight position={[-3, 2, -3]} intensity={0.4} />
      <Body />
      <mesh rotation-x={-Math.PI / 2} position={[0, -0.001, 0]}>
        <circleGeometry args={[1.4, 48]} />
        <meshStandardMaterial color="#141a2b" />
      </mesh>
      <CameraRig />
    </Canvas>
  );
}
'@

W "frontend\components\avatar\ControlPanel.tsx" @'
"use client";
import { useAvatarStore } from "@/lib/state/avatarStore";
import { BODY_LIMITS, BodyParams, calcBmi } from "@/lib/avatar/params";

const SKIN_TONES = ["#F1D3BC", "#E0B48F", "#C68642", "#A0693F", "#7A4A2A", "#4B2E1E"];
const VIEWS = ["front", "side", "back"] as const;

export default function ControlPanel() {
  const { params, view, setBody, setSkinTone, setView, reset } = useAvatarStore();
  const keys = Object.keys(BODY_LIMITS) as (keyof BodyParams)[];
  const bmi = calcBmi(params.body.weight_kg, params.body.height_cm);

  return (
    <aside className="w-80 shrink-0 overflow-y-auto border-r border-white/10 bg-[#0f1424] p-5 text-sm text-white">
      <h1 className="mb-1 text-lg font-semibold">Digital Twin Studio</h1>
      <p className="mb-5 text-xs text-white/50">Sprint 0 prototype</p>

      <div className="mb-5 flex gap-2">
        {VIEWS.map((v) => (
          <button
            key={v}
            onClick={() => setView(v)}
            className={`flex-1 rounded-md border px-2 py-1.5 capitalize ${
              view === v ? "border-white bg-white/10" : "border-white/15"
            }`}
          >
            {v}
          </button>
        ))}
      </div>

      <div className="space-y-4">
        {keys.map((k) => {
          const l = BODY_LIMITS[k];
          const val = params.body[k];
          return (
            <label key={k} className="block">
              <div className="mb-1 flex justify-between">
                <span>{l.label}</span>
                <span className="text-white/60">
                  {l.unit ? `${val} ${l.unit}` : val.toFixed(2)}
                </span>
              </div>
              <input
                type="range"
                className="w-full"
                min={l.min}
                max={l.max}
                step={l.step}
                value={val}
                onChange={(e) => setBody(k, Number(e.target.value))}
              />
            </label>
          );
        })}
      </div>

      <div className="mt-6">
        <div className="mb-2">Skin tone</div>
        <div className="flex gap-2">
          {SKIN_TONES.map((c) => (
            <button
              key={c}
              aria-label={`Skin tone ${c}`}
              onClick={() => setSkinTone(c)}
              style={{ background: c }}
              className={`h-7 w-7 rounded-full border-2 ${
                params.appearance.skin_tone === c ? "border-white" : "border-transparent"
              }`}
            />
          ))}
        </div>
      </div>

      <div className="mt-6 rounded-md bg-white/5 p-3">
        BMI: <b>{bmi.toFixed(1)}</b>
        <div className="mt-1 text-xs text-white/50">
          Shown for information only. It does not drive styling advice.
        </div>
      </div>

      <button onClick={reset} className="mt-5 w-full rounded-md border border-white/15 py-2">
        Reset
      </button>
    </aside>
  );
}
'@

W "frontend\lib\api\client.test.ts" @'
import { afterEach, describe, expect, it, vi } from "vitest";
import { ApiError, apiFetch, getHealth } from "./client";

afterEach(() => {
  vi.unstubAllGlobals();
});

function mockFetch(status: number, body: unknown) {
  vi.stubGlobal(
    "fetch",
    vi.fn().mockResolvedValue({
      ok: status >= 200 && status < 300,
      status,
      statusText: "x",
      json: async () => body,
    }),
  );
}

describe("api client", () => {
  it("returns parsed JSON on success", async () => {
    mockFetch(200, { status: "ok" });
    expect(await getHealth()).toEqual({ status: "ok" });
  });

  it("throws ApiError using the standard backend error format", async () => {
    mockFetch(503, {
      error: { code: "database_unavailable", message: "down", details: null, request_id: "r1" },
    });
    await expect(apiFetch("/health/db")).rejects.toMatchObject({
      name: "ApiError",
      status: 503,
      code: "database_unavailable",
      requestId: "r1",
    });
  });

  it("throws a network ApiError when fetch itself fails", async () => {
    vi.stubGlobal("fetch", vi.fn().mockRejectedValue(new Error("offline")));
    const err = await apiFetch("/health").catch((e) => e);
    expect(err).toBeInstanceOf(ApiError);
    expect(err.code).toBe("network_error");
  });
});
'@

W "frontend\lib\api\client.ts" @'
export interface ApiErrorBody {
  error: {
    code: string;
    message: string;
    details: unknown;
    request_id: string | null;
  };
}

export class ApiError extends Error {
  status: number;
  code: string;
  requestId: string | null;

  constructor(status: number, code: string, message: string, requestId: string | null) {
    super(message);
    this.name = "ApiError";
    this.status = status;
    this.code = code;
    this.requestId = requestId;
  }
}

const BASE_URL = process.env.NEXT_PUBLIC_API_URL ?? "http://localhost:8000";

export async function apiFetch<T>(path: string, init?: RequestInit): Promise<T> {
  let res: Response;
  try {
    res = await fetch(`${BASE_URL}/api/v1${path}`, {
      ...init,
      headers: { "Content-Type": "application/json", ...(init?.headers ?? {}) },
    });
  } catch {
    throw new ApiError(0, "network_error", "Cannot reach the server", null);
  }

  if (!res.ok) {
    let body: Partial<ApiErrorBody> | null = null;
    try {
      body = (await res.json()) as Partial<ApiErrorBody>;
    } catch {
      body = null;
    }
    throw new ApiError(
      res.status,
      body?.error?.code ?? "unknown_error",
      body?.error?.message ?? res.statusText,
      body?.error?.request_id ?? null,
    );
  }
  return (await res.json()) as T;
}

export const getHealth = () => apiFetch<{ status: string }>("/health");
'@

W "frontend\lib\avatar\avatar.test.ts" @'
import { describe, it, expect } from "vitest";
import { calcBmi, clampBody, DEFAULT_PARAMS } from "./params";
import {
  computeLayout,
  createBodyGeometry,
  updateBodyGeometry,
  RINGS,
  SEGMENTS,
} from "./bodyGeometry";

describe("params", () => {
  it("calculates BMI", () => {
    expect(calcBmi(70, 175)).toBeCloseTo(22.86, 1);
  });
  it("clamps out-of-range values", () => {
    const b = clampBody({ ...DEFAULT_PARAMS.body, waist_cm: 500, height_cm: 10 });
    expect(b.waist_cm).toBe(130);
    expect(b.height_cm).toBe(140);
  });
});

describe("body geometry", () => {
  it("wider waist gives wider waist ring", () => {
    const a = computeLayout({ ...DEFAULT_PARAMS.body, waist_cm: 70 });
    const b = computeLayout({ ...DEFAULT_PARAMS.body, waist_cm: 100 });
    expect(b.keys[2].a).toBeGreaterThan(a.keys[2].a);
  });
  it("updates vertices in place without changing vertex count", () => {
    const g = createBodyGeometry();
    updateBodyGeometry(g, DEFAULT_PARAMS.body);
    const count = g.getAttribute("position").count;
    updateBodyGeometry(g, { ...DEFAULT_PARAMS.body, hip_cm: 120 });
    expect(g.getAttribute("position").count).toBe(count);
    expect(count).toBe(RINGS * (SEGMENTS + 1));
  });
  it("produces no NaN values", () => {
    const g = createBodyGeometry();
    updateBodyGeometry(g, DEFAULT_PARAMS.body);
    const arr = g.getAttribute("position").array as Float32Array;
    expect(Array.from(arr).every(Number.isFinite)).toBe(true);
  });
});
'@

W "frontend\lib\avatar\bodyGeometry.ts" @'
import * as THREE from "three";
import type { BodyParams } from "./params";
import { clampBody } from "./params";

export const RINGS = 24;
export const SEGMENTS = 32;
const DEPTH_RATIO = 0.6;

// Convert a circumference (cm) to ellipse half-width (a) and half-depth (b) in metres.
export function circToRadii(circCm: number) {
  const mean = circCm / 100 / (2 * Math.PI);
  const a = mean / Math.sqrt((1 + DEPTH_RATIO ** 2) / 2);
  return { a, b: a * DEPTH_RATIO };
}

interface Key {
  t: number;
  a: number;
  b: number;
}

export function computeLayout(input: BodyParams) {
  const p = clampBody(input);
  const H = p.height_cm / 100;
  const s = H / 1.72;
  const hipFrac = 0.47 + (p.leg_ratio - 0.5) * 0.08;
  const T = 0.33 + (p.torso_ratio - 0.5) * 0.06;
  const hipY = hipFrac * H;
  const torsoH = T * H;
  const shY = hipY + torsoH;
  const neckBaseY = hipY + torsoH * 1.1;

  const hip = circToRadii(p.hip_cm);
  const waist = circToRadii(p.waist_cm);
  const chest = circToRadii(p.chest_cm);
  const sh = { a: p.shoulder_cm / 200, b: chest.b * 0.85 };
  const neck = { a: 0.05 * s, b: 0.045 * s };

  const keys: Key[] = [
    { t: 0, a: hip.a * 0.95, b: hip.b * 0.95 },
    { t: 0.12, a: hip.a, b: hip.b },
    { t: 0.5, a: waist.a, b: waist.b },
    { t: 0.78, a: chest.a, b: chest.b },
    { t: 1.0, a: sh.a, b: sh.b },
    { t: 1.05, a: sh.a * 0.45, b: sh.b * 0.65 },
    { t: 1.1, a: neck.a, b: neck.b },
  ];

  return { p, H, s, hipY, shY, neckBaseY, torsoH, keys, hip, sh, neck };
}

function sampleKeys(keys: Key[], i: number) {
  const t = keys[0].t + (keys[keys.length - 1].t - keys[0].t) * (i / (RINGS - 1));
  let k = 0;
  while (k < keys.length - 2 && t > keys[k + 1].t) k++;
  const k0 = keys[k];
  const k1 = keys[k + 1];
  const u = (t - k0.t) / (k1.t - k0.t);
  const e = u * u * (3 - 2 * u);
  return {
    t,
    a: k0.a + (k1.a - k0.a) * e,
    b: k0.b + (k1.b - k0.b) * e,
  };
}

// Creates the torso mesh ONCE with a fixed vertex count.
export function createBodyGeometry(): THREE.BufferGeometry {
  const geo = new THREE.BufferGeometry();
  const vertCount = RINGS * (SEGMENTS + 1);
  geo.setAttribute(
    "position",
    new THREE.BufferAttribute(new Float32Array(vertCount * 3), 3)
  );
  const indices: number[] = [];
  for (let i = 0; i < RINGS - 1; i++) {
    for (let j = 0; j < SEGMENTS; j++) {
      const a = i * (SEGMENTS + 1) + j;
      const b = a + SEGMENTS + 1;
      indices.push(a, b, a + 1, b, b + 1, a + 1);
    }
  }
  geo.setIndex(indices);
  return geo;
}

// Moves existing vertices in place (no new geometry is created).
export function updateBodyGeometry(geo: THREE.BufferGeometry, body: BodyParams) {
  const { keys, hipY, torsoH } = computeLayout(body);
  const pos = geo.getAttribute("position") as THREE.BufferAttribute;
  for (let i = 0; i < RINGS; i++) {
    const r = sampleKeys(keys, i);
    const y = hipY + r.t * torsoH;
    for (let j = 0; j <= SEGMENTS; j++) {
      const phi = (j / SEGMENTS) * Math.PI * 2;
      pos.setXYZ(i * (SEGMENTS + 1) + j, r.a * Math.sin(phi), y, r.b * Math.cos(phi));
    }
  }
  pos.needsUpdate = true;
  geo.computeVertexNormals();
  geo.computeBoundingSphere();
}
'@

W "frontend\lib\avatar\params.ts" @'
export interface BodyParams {
  height_cm: number;
  weight_kg: number;
  shoulder_cm: number;
  chest_cm: number;
  waist_cm: number;
  hip_cm: number;
  arm_ratio: number;
  leg_ratio: number;
  torso_ratio: number;
}

export interface AvatarParams {
  schema_version: 1;
  body: BodyParams;
  appearance: { skin_tone: string };
}

export const DEFAULT_PARAMS: AvatarParams = {
  schema_version: 1,
  body: {
    height_cm: 172,
    weight_kg: 68,
    shoulder_cm: 44,
    chest_cm: 94,
    waist_cm: 80,
    hip_cm: 96,
    arm_ratio: 0.5,
    leg_ratio: 0.5,
    torso_ratio: 0.5,
  },
  appearance: { skin_tone: "#C68642" },
};

export const BODY_LIMITS: Record<
  keyof BodyParams,
  { min: number; max: number; step: number; label: string; unit: string }
> = {
  height_cm: { min: 140, max: 210, step: 1, label: "Height", unit: "cm" },
  weight_kg: { min: 35, max: 160, step: 1, label: "Weight", unit: "kg" },
  shoulder_cm: { min: 34, max: 60, step: 1, label: "Shoulder width", unit: "cm" },
  chest_cm: { min: 70, max: 140, step: 1, label: "Chest", unit: "cm" },
  waist_cm: { min: 55, max: 130, step: 1, label: "Waist", unit: "cm" },
  hip_cm: { min: 70, max: 145, step: 1, label: "Hips", unit: "cm" },
  arm_ratio: { min: 0, max: 1, step: 0.01, label: "Arm length", unit: "" },
  leg_ratio: { min: 0, max: 1, step: 0.01, label: "Leg length", unit: "" },
  torso_ratio: { min: 0, max: 1, step: 0.01, label: "Torso length", unit: "" },
};

export function clamp(v: number, min: number, max: number) {
  return Math.min(max, Math.max(min, v));
}

export function clampBody(b: BodyParams): BodyParams {
  const out = { ...b };
  (Object.keys(BODY_LIMITS) as (keyof BodyParams)[]).forEach((k) => {
    out[k] = clamp(b[k], BODY_LIMITS[k].min, BODY_LIMITS[k].max);
  });
  return out;
}

// BMI = weight (kg) / height (m)^2. Display only, never used alone for styling.
export function calcBmi(weightKg: number, heightCm: number): number {
  const h = heightCm / 100;
  return weightKg / (h * h);
}
'@

W "frontend\lib\state\avatarStore.ts" @'
import { create } from "zustand";
import {
  AvatarParams,
  BodyParams,
  DEFAULT_PARAMS,
  BODY_LIMITS,
  clamp,
} from "../avatar/params";

export type ViewName = "front" | "side" | "back";

interface AvatarState {
  params: AvatarParams;
  view: ViewName;
  setBody: (key: keyof BodyParams, value: number) => void;
  setSkinTone: (hex: string) => void;
  setView: (v: ViewName) => void;
  reset: () => void;
}

export const useAvatarStore = create<AvatarState>((set) => ({
  params: DEFAULT_PARAMS,
  view: "front",
  setBody: (key, value) =>
    set((s) => ({
      params: {
        ...s.params,
        body: {
          ...s.params.body,
          [key]: clamp(value, BODY_LIMITS[key].min, BODY_LIMITS[key].max),
        },
      },
    })),
  setSkinTone: (hex) =>
    set((s) => ({ params: { ...s.params, appearance: { skin_tone: hex } } })),
  setView: (view) => set({ view }),
  reset: () => set({ params: DEFAULT_PARAMS, view: "front" }),
}));
'@

W "frontend\postcss.config.mjs" @'
const config = {
  plugins: {
    "@tailwindcss/postcss": {},
  },
};

export default config;
'@

# the studio now lives at /studio, so remove the old home page (two pages for "/" is an error)
$oldPage = Join-Path $root "frontend\app\page.tsx"
if (Test-Path $oldPage) { Remove-Item $oldPage -Force; Write-Host "Removed old frontend\app\page.tsx" }

# .env: create from example only if missing (never overwrite your secrets)
if (-not (Test-Path (Join-Path $root ".env"))) {
  Copy-Item (Join-Path $root ".env.example") (Join-Path $root ".env")
  Write-Host "Created .env from .env.example. YOU must edit it (see end of output)." -ForegroundColor Yellow
}

# warn about the accidental install in the project root
if (Test-Path (Join-Path $root "package.json")) {
  Write-Host "WARNING: there is a package.json in the project root (outside frontend). It is probably from an install in the wrong folder. Check it, and delete it with its node_modules and package-lock.json if it only lists tailwindcss/postcss." -ForegroundColor Yellow
}

# ---------------- frontend ----------------
Write-Host "[2/6] Fixing frontend/package.json..." -ForegroundColor Cyan
$pkgPath = Join-Path $root "frontend\package.json"
if (Test-Path $pkgPath) {
  $pkg = Get-Content $pkgPath -Raw | ConvertFrom-Json
} else {
  $pkg = [pscustomobject]@{ name = "frontend"; version = "1.0.0" }
}
foreach ($n in "type", "main", "directories") {
  if ($pkg.PSObject.Properties.Name -contains $n) { $pkg.PSObject.Properties.Remove($n) }
}
$pkg | Add-Member -NotePropertyName private -NotePropertyValue $true -Force
$pkg | Add-Member -NotePropertyName scripts -NotePropertyValue ([pscustomobject]@{
  dev = "next dev"; build = "next build"; start = "next start"; test = "vitest run"
}) -Force
[System.IO.File]::WriteAllText($pkgPath, ($pkg | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding $false))

$tsconfig = Join-Path $root "frontend\tsconfig.json"
if (-not (Test-Path $tsconfig)) {
  W "frontend\tsconfig.json" @'
{
  "compilerOptions": {
    "target": "ES2017",
    "lib": ["dom", "dom.iterable", "esnext"],
    "allowJs": true,
    "skipLibCheck": true,
    "strict": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "esnext",
    "moduleResolution": "bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "preserve",
    "incremental": true,
    "plugins": [{ "name": "next" }],
    "paths": { "@/*": ["./*"] }
  },
  "include": ["next-env.d.ts", "**/*.ts", "**/*.tsx", ".next/types/**/*.ts"],
  "exclude": ["node_modules"]
}
'@
}

Write-Host "[3/6] Installing frontend libraries (npm)..." -ForegroundColor Cyan
Push-Location (Join-Path $root "frontend")
& npm.cmd install next react react-dom three @react-three/fiber @react-three/drei zustand three-stdlib
if ($LASTEXITCODE -ne 0) { throw "npm install (dependencies) failed" }
& npm.cmd install -D typescript @types/node @types/react @types/react-dom @types/three vitest tailwindcss @tailwindcss/postcss postcss
if ($LASTEXITCODE -ne 0) { throw "npm install (dev dependencies) failed" }

Write-Host "[4/6] Running frontend tests..." -ForegroundColor Cyan
& npm.cmd test
$frontendOk = ($LASTEXITCODE -eq 0)
Pop-Location

# ---------------- backend ----------------
Write-Host "[5/6] Creating backend virtual environment and installing libraries..." -ForegroundColor Cyan
Push-Location (Join-Path $root "backend")
if (-not (Test-Path ".venv")) { python -m venv .venv }
& .\.venv\Scripts\python.exe -m pip install --upgrade pip
& .\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt
if ($LASTEXITCODE -ne 0) { throw "pip install failed" }

Write-Host "[6/6] Running backend tests..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m pytest
$backendOk = ($LASTEXITCODE -eq 0)
Pop-Location

Write-Host ""
Write-Host "================ RESULT ================" -ForegroundColor Cyan
Write-Host ("Frontend tests: " + $(if ($frontendOk) { "PASSED" } else { "FAILED" }))
Write-Host ("Backend tests:  " + $(if ($backendOk) { "PASSED" } else { "FAILED" }))
Write-Host ""
Write-Host "NEXT STEPS" -ForegroundColor Yellow
Write-Host "1. Edit .env in the project root: set DATABASE_URL to your Supabase Session-pooler string (never share it)."
Write-Host "2. Backend:  cd backend ; .venv\Scripts\Activate.ps1 ; uvicorn app.main:app --reload"
Write-Host "   Open http://localhost:8000/api/v1/health  and  /api/v1/health/db"
Write-Host "3. Frontend (second terminal): cd frontend ; npm run dev"
Write-Host "   Open http://localhost:3000  and  http://localhost:3000/studio"
