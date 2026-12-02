"""Body proportions and height, used only to give small positive nudges and optional tips.

Weight and BMI are never used here or anywhere else in the fashion engine.
"""
from app.engines.fashion.types import BodyInfo

SHAPES = ("rectangle", "hourglass", "pear", "apple", "inverted_triangle", "athletic")


def infer_body_shape(chest_cm: float, waist_cm: float, hip_cm: float) -> str:
    """A rough label from the three circumferences. Approximate, and only ever a gentle nudge."""
    if min(chest_cm, waist_cm, hip_cm) <= 0:
        return "rectangle"
    if hip_cm >= chest_cm * 1.08:
        return "pear"
    if chest_cm >= hip_cm * 1.08:
        return "inverted_triangle"
    average = (chest_cm + hip_cm) / 2
    ratio = waist_cm / average if average else 1.0
    if ratio <= 0.75:
        return "hourglass"
    if ratio >= 0.95:
        return "apple"
    return "rectangle"


def effective_shape(body: BodyInfo | None) -> str | None:
    if body is None:
        return None
    if body.body_shape in SHAPES:
        return body.body_shape
    return infer_body_shape(body.chest_cm, body.waist_cm, body.hip_cm)


def height_band(height_cm: float | None) -> str | None:
    if height_cm is None:
        return None
    if height_cm < 160:
        return "short"
    if height_cm > 178:
        return "tall"
    return "average"