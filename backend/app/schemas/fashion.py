import uuid
from typing import Literal

from pydantic import BaseModel, ConfigDict

Occasion = Literal["casual", "work", "party", "wedding", "sports"]
Weather = Literal["hot", "mild", "cold"]
Focus = Literal["all", "womenswear", "menswear"]
Undertone = Literal["cool", "warm", "neutral"]


class RecommendationRequest(BaseModel):
    # Unknown fields are refused, so weight, BMI or anything else cannot be sent in.
    model_config = ConfigDict(extra="forbid")

    occasion: Occasion
    weather: Weather
    focus: Focus = "all"
    avatar_id: uuid.UUID | None = None


class SkinProfileIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    undertone: Undertone | None  # required; null clears it


class SkinProfileOut(BaseModel):
    undertone: str | None = None


class PaletteColourOut(BaseModel):
    name: str
    hex: str
    reason: str


class PaletteOut(BaseModel):
    best: list[PaletteColourOut]
    neutrals: list[PaletteColourOut]
    sparingly: list[PaletteColourOut]


class PieceOut(BaseModel):
    slot: str
    item_id: str
    name: str
    category: str
    colour_name: str
    colour_hex: str


class OutfitOut(BaseModel):
    name: str
    summary: str
    audience: str
    pieces: list[PieceOut]
    reasons: list[str]
    score: float


class StyleItemOut(BaseModel):
    item_id: str
    name: str
    reason: str


class StyleGroupOut(BaseModel):
    category: str
    label: str
    items: list[StyleItemOut]


class UsedInputsOut(BaseModel):
    occasion: str
    weather: str
    focus: str
    undertone: str | None
    skin_tone_hex: str | None
    body_shape: str | None
    height_band: str | None
    styles: list[str]
    categories: list[str]
    budget_min: int | None
    budget_max: int | None
    currency: str


class RecommendationOut(BaseModel):
    rules_version: str
    used: UsedInputsOut
    palette: PaletteOut
    styles: list[StyleGroupOut]
    outfits: list[OutfitOut]
    tips: list[str]
    notes: list[str]