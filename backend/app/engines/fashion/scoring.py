"""Scores garments for one person and one situation. Preferences carry the most weight, and
nothing is ever excluded because of body shape or weight."""
from dataclasses import dataclass

from app.engines.fashion.catalog import CATALOG, CATEGORY_LABELS, Garment
from app.engines.fashion.types import FashionInputs

OCCASION_FORMALITY = {"casual": 0.5, "work": 2.5, "party": 2.0, "wedding": 3.5, "sports": 0.0}
OCCASION_LABELS = {
    "casual": "everyday wear",
    "work": "work",
    "party": "a party",
    "wedding": "a wedding or festive event",
    "sports": "sports and workouts",
}
WEATHER_TARGET_WARMTH = {"hot": 0.5, "mild": 1.5, "cold": 2.5}
WEATHER_LABELS = {"hot": "hot", "mild": "mild", "cold": "cold"}

STYLE_LABELS = {
    "casual": "casual",
    "smart_casual": "smart casual",
    "formal": "formal",
    "streetwear": "streetwear",
    "ethnic": "ethnic",
    "sporty": "sporty",
    "minimalist": "minimalist",
    "party": "party",
}

SHAPE_LABELS = {
    "rectangle": "rectangle",
    "hourglass": "hourglass",
    "pear": "pear",
    "apple": "apple",
    "inverted_triangle": "inverted triangle",
    "athletic": "athletic",
}

WEIGHTS = {"occasion": 0.10, "style": 0.28, "category": 0.18, "weather": 0.17, "budget": 0.12, "formality": 0.15}

# Rough price ranges per tier in rupees, and rough exchange rates. Both are estimates that real
# product prices will replace in Sprint 9.
TIER_RANGE_INR = {1: (200, 800), 2: (600, 2000), 3: (1500, 5000), 4: (4000, 20000)}
APPROX_TO_INR = {"INR": 1.0, "USD": 83.0, "EUR": 90.0, "GBP": 105.0}

MAX_BOOST = 0.08  # the most any single body or height nudge can add


@dataclass
class ScoredItem:
    item: Garment
    score: float
    reasons: list
    cautions: list


def to_inr(amount: int, currency: str) -> float:
    return amount * APPROX_TO_INR.get(currency, 1.0)


def eligible(item: Garment, inputs: FashionInputs) -> bool:
    if inputs.occasion not in item.occasions:
        return False
    if inputs.focus == "womenswear" and item.audience == "masculine":
        return False
    if inputs.focus == "menswear" and item.audience == "feminine":
        return False
    if inputs.weather == "hot" and item.warmth >= 3:
        return False
    if inputs.weather == "cold" and item.warmth == 0 and item.slot in ("bottom", "footwear"):
        return False
    return True


def _category_fit(item: Garment, inputs: FashionInputs) -> float:
    if item.category in inputs.categories:
        return 1.0
    if item.slot in ("footwear", "accessory"):
        return 0.6  # every outfit needs these, so not choosing them is not a "no"
    return 0.5 if not inputs.categories else 0.35


def _style_fit(item: Garment, inputs: FashionInputs):
    if not inputs.styles:
        return 0.5, None
    shared = [s for s in inputs.styles if s in item.styles]
    if shared:
        return 1.0, shared[0]
    return 0.3, None


def _budget_fit(item: Garment, inputs: FashionInputs):
    if inputs.budget_max is None:
        return 0.7, None
    cap = to_inr(inputs.budget_max, inputs.currency)
    low, high = TIER_RANGE_INR[item.tier]
    if cap >= high:
        return 1.0, "ok"
    if cap >= low:
        return 0.7, None
    return 0.25, "over"


def score_item(item: Garment, inputs: FashionInputs, shape: str | None, band: str | None) -> ScoredItem:
    reasons: list = []
    cautions: list = []

    style_fit, shared_style = _style_fit(item, inputs)
    category_fit = _category_fit(item, inputs)
    weather_fit = max(0.0, 1 - 0.4 * abs(item.warmth - WEATHER_TARGET_WARMTH[inputs.weather]))
    budget_fit, budget_flag = _budget_fit(item, inputs)
    formality_fit = max(0.0, 1 - 0.3 * abs(item.formality - OCCASION_FORMALITY[inputs.occasion]))

    base = (
        WEIGHTS["occasion"] * 1.0
        + WEIGHTS["style"] * style_fit
        + WEIGHTS["category"] * category_fit
        + WEIGHTS["weather"] * weather_fit
        + WEIGHTS["budget"] * budget_fit
        + WEIGHTS["formality"] * formality_fit
    )

    boost = 0.0
    shape_boost = min(MAX_BOOST, item.boosts.get(shape, 0.0)) if shape else 0.0
    height_boost = min(MAX_BOOST, item.boosts.get(band, 0.0)) if band else 0.0
    boost = shape_boost + height_boost

    if shared_style:
        reasons.append(f"Matches your {STYLE_LABELS[shared_style]} style")
    if item.category in inputs.categories:
        reasons.append(f"From your preferred {CATEGORY_LABELS[item.category].lower()}")
    if weather_fit >= 0.9:
        reasons.append(f"Comfortable in {WEATHER_LABELS[inputs.weather]} weather")
    if budget_flag == "ok":
        reasons.append("Typically within your budget")
    if shape_boost > 0 and shape:
        reasons.append(f"Often flatters a {SHAPE_LABELS[shape]} shape (optional)")
    if height_boost > 0 and band:
        reasons.append("Works well for your height")
    if budget_flag == "over":
        cautions.append("Often above your budget")
    if not reasons:
        reasons.append(f"A good fit for {OCCASION_LABELS[inputs.occasion]}")

    return ScoredItem(item, min(1.0, base + boost), reasons[:3], cautions)


def score_all(inputs: FashionInputs, shape: str | None, band: str | None) -> list:
    scored = [score_item(i, inputs, shape, band) for i in CATALOG if eligible(i, inputs)]
    scored.sort(key=lambda s: (-s.score, s.item.id))
    return scored