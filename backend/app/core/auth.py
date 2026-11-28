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