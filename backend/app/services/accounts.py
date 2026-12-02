import logging
import uuid

import httpx
from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.config import Settings
from app.core.errors import AppError
from app.repositories import avatars as avatars_repo
from app.repositories import consents, profiles
from app.repositories import skin_profiles as skin_repo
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
    skin_repo.delete_skin_profile(db, user.id)
    preferences_repo.delete_preferences(db, user.id)
    profiles.delete_profile(db, user.id)
    consents.delete_all_consents(db, user.id)