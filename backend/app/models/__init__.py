"""Database models. Import them here so Base.metadata knows every table."""
from app.models.avatar import Avatar, AvatarVersion
from app.models.consent import Consent
from app.models.preferences import Preferences
from app.models.profile import Profile
from app.models.skin_profile import SkinProfile

__all__ = ["Avatar", "AvatarVersion", "Consent", "Preferences", "Profile", "SkinProfile"]