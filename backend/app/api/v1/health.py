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