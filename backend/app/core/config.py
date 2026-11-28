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