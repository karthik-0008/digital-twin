"""Database models. Import them here so Base.metadata knows every table."""
from app.models.consent import Consent
from app.models.preferences import Preferences
from app.models.profile import Profile

__all__ = ["Consent", "Preferences", "Profile"]