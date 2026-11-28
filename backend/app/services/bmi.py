from app.models.profile import Profile
from app.schemas.body import MeasurementsOut


def calculate_bmi(weight_kg: float | None, height_cm: float | None) -> float | None:
    """BMI = weight (kg) / height (m)^2, one decimal. Never stored; calculated on read."""
    if not weight_kg or not height_cm:
        return None
    metres = height_cm / 100
    return round(weight_kg / (metres * metres), 1)


def measurements_from_profile(profile: Profile | None) -> MeasurementsOut:
    if profile is None:
        return MeasurementsOut()
    return MeasurementsOut(
        height_cm=profile.height_cm,
        weight_kg=profile.weight_kg,
        bmi=calculate_bmi(profile.weight_kg, profile.height_cm),
    )