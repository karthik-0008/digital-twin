"""The fashion recommendation engine. Pure rules, no AI model and no database, so every
suggestion can be explained. Weight and BMI are not inputs and are never used."""
from app.engines.fashion.catalog import CATEGORY_LABELS, CATEGORY_ORDER
from app.engines.fashion.colors import build_palette, valid_hex
from app.engines.fashion.outfits import build_outfits
from app.engines.fashion.scoring import score_all
from app.engines.fashion.shapes import effective_shape, height_band
from app.engines.fashion.tips import build_tips
from app.engines.fashion.types import (
    FashionInputs,
    Recommendation,
    StyleGroup,
    StyleItem,
    UsedInputs,
)

RULES_VERSION = "1.0"


def _style_groups(scored: list, inputs: FashionInputs) -> tuple:
    wanted = [c for c in CATEGORY_ORDER if c in inputs.categories] or list(CATEGORY_ORDER)
    groups = []
    for category in wanted:
        items = [s for s in scored if s.item.category == category][:3]
        if not items:
            continue
        groups.append(
            StyleGroup(
                category=category,
                label=CATEGORY_LABELS[category],
                items=tuple(StyleItem(s.item.id, s.item.name, s.reasons[0]) for s in items),
            )
        )
    return tuple(groups)


def recommend(inputs: FashionInputs) -> Recommendation:
    skin_hex = inputs.skin_hex if valid_hex(inputs.skin_hex) else None
    shape = effective_shape(inputs.body)
    band = height_band(inputs.height_cm)

    palette, non_neutral, neutrals = build_palette(inputs.undertone, skin_hex)
    scored = score_all(inputs, shape, band)
    outfits = build_outfits(scored, inputs, non_neutral, neutrals)

    notes = []
    if inputs.undertone is None:
        notes.append(
            "You have not set your skin undertone yet, so the palette is general. "
            "Take the quick quiz for colours chosen for you."
        )
    if skin_hex is None:
        notes.append("Create an avatar to include your skin tone in the colour advice.")
    if inputs.budget_max is not None and inputs.currency != "INR":
        notes.append("Budgets in other currencies are converted roughly until real product prices arrive.")
    if inputs.budget_max is not None:
        notes.append("Price levels are estimates for now. Real products and prices arrive in a later update.")
    notes.append(
        "Suggestions follow common styling guidelines and your saved preferences. "
        "Body shape only gives small optional nudges, and weight is never used."
    )

    used = UsedInputs(
        occasion=inputs.occasion,
        weather=inputs.weather,
        focus=inputs.focus,
        undertone=inputs.undertone,
        skin_tone_hex=skin_hex,
        body_shape=shape,
        height_band=band,
        styles=inputs.styles,
        categories=inputs.categories,
        budget_min=inputs.budget_min,
        budget_max=inputs.budget_max,
        currency=inputs.currency,
    )
    return Recommendation(
        rules_version=RULES_VERSION,
        used=used,
        palette=palette,
        styles=_style_groups(scored, inputs),
        outfits=outfits,
        tips=build_tips(inputs, shape, band),
        notes=tuple(notes),
    )