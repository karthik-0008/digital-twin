from dataclasses import dataclass, field


@dataclass(frozen=True)
class BodyInfo:
    """Proportions from the person's avatar. Weight is deliberately not part of this."""

    shoulder_cm: float
    chest_cm: float
    waist_cm: float
    hip_cm: float
    body_shape: str  # the avatar's label, or "custom" when the person tuned the sliders


@dataclass(frozen=True)
class FashionInputs:
    occasion: str  # casual | work | party | wedding | sports
    weather: str  # hot | mild | cold
    focus: str = "all"  # all | womenswear | menswear (chosen by the person, never guessed)
    undertone: str | None = None  # cool | warm | neutral
    skin_hex: str | None = None
    body: BodyInfo | None = None
    height_cm: float | None = None
    styles: tuple[str, ...] = ()
    categories: tuple[str, ...] = ()
    budget_min: int | None = None
    budget_max: int | None = None
    currency: str = "INR"


@dataclass(frozen=True)
class PaletteColour:
    name: str
    hex: str
    reason: str


@dataclass(frozen=True)
class Palette:
    best: tuple[PaletteColour, ...]
    neutrals: tuple[PaletteColour, ...]
    sparingly: tuple[PaletteColour, ...]


@dataclass(frozen=True)
class Piece:
    slot: str
    item_id: str
    name: str
    category: str
    colour_name: str
    colour_hex: str


@dataclass(frozen=True)
class Outfit:
    name: str
    summary: str
    audience: str  # unisex | womenswear | menswear
    pieces: tuple[Piece, ...]
    reasons: tuple[str, ...]
    score: float


@dataclass(frozen=True)
class StyleItem:
    item_id: str
    name: str
    reason: str


@dataclass(frozen=True)
class StyleGroup:
    category: str
    label: str
    items: tuple[StyleItem, ...]


@dataclass(frozen=True)
class UsedInputs:
    occasion: str
    weather: str
    focus: str
    undertone: str | None
    skin_tone_hex: str | None
    body_shape: str | None
    height_band: str | None
    styles: tuple[str, ...]
    categories: tuple[str, ...]
    budget_min: int | None
    budget_max: int | None
    currency: str


@dataclass(frozen=True)
class Recommendation:
    rules_version: str
    used: UsedInputs
    palette: Palette
    styles: tuple[StyleGroup, ...]
    outfits: tuple[Outfit, ...]
    tips: tuple[str, ...]
    notes: tuple[str, ...] = field(default_factory=tuple)