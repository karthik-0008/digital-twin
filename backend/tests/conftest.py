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