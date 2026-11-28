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