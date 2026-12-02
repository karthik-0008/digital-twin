"""Colour rules.

These are common styling guidelines, not laws. They are kept as plain data so they are easy to
read and change. Fit numbers are (warm, cool, neutral) undertone fit from 0 to 1.
"""
import re
from dataclasses import dataclass

from app.engines.fashion.types import Palette, PaletteColour


@dataclass(frozen=True)
class Colour:
    name: str
    hex: str
    lightness: float  # approximate CIE L*, 0 (black) to 100 (white)
    family: str  # neutral | earth | jewel | bright | pastel
    fit: tuple[float, float, float]  # warm, cool, neutral undertone
    occasions: frozenset


def _c(name, hex_, lightness, family, fit, occasions):
    return Colour(name, hex_, lightness, family, fit, frozenset(occasions.split()))


ALL = "casual work party wedding sports"

PALETTE: tuple[Colour, ...] = (
    # ----- neutrals -----
    # Black and plain white are often avoided at Indian weddings, so they are not offered there.
    _c("Black", "#111111", 5, "neutral", (0.6, 0.8, 0.8), "casual work party sports"),
    _c("Charcoal", "#36454F", 28, "neutral", (0.6, 0.8, 0.8), ALL),
    _c("Grey", "#8E8E8E", 60, "neutral", (0.5, 0.7, 0.7), "casual work sports"),
    _c("Light grey", "#D0D0D0", 83, "neutral", (0.4, 0.8, 0.7), "casual work"),
    _c("White", "#FFFFFF", 100, "neutral", (0.5, 0.9, 0.8), "casual work party sports"),
    _c("Cream", "#F3EAD3", 93, "neutral", (0.95, 0.5, 0.8), "casual work party wedding"),
    _c("Beige", "#D6C2A1", 79, "neutral", (0.95, 0.4, 0.8), "casual work party wedding"),
    _c("Camel", "#BE9560", 64, "neutral", (0.95, 0.3, 0.7), "casual work party"),
    _c("Brown", "#6B4423", 34, "neutral", (0.9, 0.3, 0.7), "casual work"),
    _c("Taupe", "#8B7E74", 54, "neutral", (0.8, 0.5, 0.8), "casual work"),
    _c("Navy", "#1F2A44", 18, "neutral", (0.6, 0.95, 0.85), ALL),
    _c("Denim blue", "#4A6FA5", 46, "neutral", (0.5, 0.85, 0.85), "casual party"),
    # ----- earth tones -----
    _c("Olive", "#6B7A2F", 48, "earth", (0.95, 0.3, 0.7), "casual work party"),
    _c("Mustard", "#D4A017", 70, "earth", (0.95, 0.2, 0.6), "casual party wedding"),
    _c("Rust", "#B7410E", 42, "earth", (0.95, 0.2, 0.6), "casual party wedding"),
    _c("Terracotta", "#C66B3D", 55, "earth", (0.95, 0.2, 0.65), "casual party wedding"),
    _c("Khaki", "#BDB76B", 72, "earth", (0.9, 0.3, 0.6), "casual work"),
    # ----- jewel tones -----
    _c("Forest green", "#2E5E3E", 35, "jewel", (0.7, 0.7, 0.85), "casual work party wedding"),
    _c("Maroon", "#7A1F2B", 22, "jewel", (0.8, 0.6, 0.85), ALL),
    _c("Emerald", "#0E7C5A", 45, "jewel", (0.6, 0.95, 0.85), "casual work party wedding"),
    _c("Teal", "#1C7C7D", 45, "jewel", (0.7, 0.85, 0.9), "casual work party sports"),
    _c("Royal blue", "#2B4FBF", 37, "jewel", (0.5, 0.95, 0.8), ALL),
    _c("Purple", "#6B3FA0", 33, "jewel", (0.4, 0.95, 0.7), "casual party wedding"),
    _c("Plum", "#5B2A52", 25, "jewel", (0.5, 0.9, 0.8), "casual work party wedding"),
    _c("Burgundy", "#6D1A36", 20, "jewel", (0.6, 0.9, 0.85), "casual work party wedding"),
    # ----- bright colours -----
    _c("Red", "#C0262D", 40, "bright", (0.8, 0.85, 0.9), "casual party wedding sports"),
    _c("Magenta", "#C2185B", 40, "bright", (0.4, 0.9, 0.75), "casual party wedding"),
    _c("Coral", "#F26B5B", 60, "bright", (0.9, 0.3, 0.7), "casual party wedding"),
    _c("Orange", "#E67E22", 62, "bright", (0.9, 0.15, 0.6), "casual party wedding sports"),
    _c("Yellow", "#F2C94C", 82, "bright", (0.9, 0.25, 0.65), "casual party wedding"),
    # ----- pastels and soft shades -----
    _c("Peach", "#FFBE98", 81, "pastel", (0.9, 0.3, 0.7), "casual party wedding"),
    _c("Blush", "#F4C7C3", 82, "pastel", (0.7, 0.6, 0.8), "casual party wedding"),
    _c("Rose pink", "#E8A0B4", 72, "pastel", (0.4, 0.9, 0.7), "casual party wedding"),
    _c("Lavender", "#B8A9E0", 72, "pastel", (0.3, 0.9, 0.7), "casual party"),
    _c("Sky blue", "#87CEEB", 79, "pastel", (0.4, 0.9, 0.7), "casual work sports"),
    _c("Mint", "#B7E4C7", 86, "pastel", (0.4, 0.85, 0.7), "casual party"),
)

GOLD = Colour("Gold", "#C9A227", 68, "neutral", (0.95, 0.3, 0.7), frozenset(ALL.split()))
SILVER = Colour("Silver", "#BFC1C2", 78, "neutral", (0.3, 0.95, 0.7), frozenset(ALL.split()))

BY_NAME = {c.name: c for c in (*PALETTE, GOLD, SILVER)}

# How well each colour family suits each skin depth.
DEPTH_FIT = {
    "deep": {"bright": 1.0, "jewel": 1.0, "pastel": 0.75, "earth": 0.75, "neutral": 0.8},
    "light": {"pastel": 1.0, "jewel": 0.95, "earth": 0.7, "bright": 0.7, "neutral": 0.8},
    "medium": {"bright": 0.85, "jewel": 0.85, "pastel": 0.85, "earth": 0.85, "neutral": 0.8},
}

UNDERTONE_INDEX = {"warm": 0, "cool": 1, "neutral": 2}
HEX_RE = re.compile(r"^#[0-9a-fA-F]{6}$")


def valid_hex(value: str | None) -> bool:
    return bool(value) and bool(HEX_RE.match(value))


def srgb_lightness(hex_colour: str) -> float:
    """Approximate CIE L* (0 to 100) of an sRGB colour like '#C68642'."""
    r, g, b = (int(hex_colour[i : i + 2], 16) / 255 for i in (1, 3, 5))

    def linear(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    y = 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    f = y ** (1 / 3) if y > 0.008856 else 7.787 * y + 16 / 116
    return 116 * f - 16


def skin_depth(skin_lightness: float) -> str:
    if skin_lightness >= 72:
        return "light"
    if skin_lightness >= 52:
        return "medium"
    return "deep"


def undertone_fit(colour: Colour, undertone: str | None) -> float:
    if undertone is None:
        return 0.6  # no information: nothing is favoured
    return colour.fit[UNDERTONE_INDEX[undertone]]


def contrast_score(colour: Colour, skin_lightness: float | None) -> float:
    if skin_lightness is None:
        return 0.6
    return min(1.0, abs(colour.lightness - skin_lightness) / 35)


def depth_fit(colour: Colour, skin_lightness: float | None) -> float:
    if skin_lightness is None:
        return 0.8
    return DEPTH_FIT[skin_depth(skin_lightness)][colour.family]


def score_colour(colour: Colour, undertone: str | None, skin_lightness: float | None) -> float:
    return (
        0.55 * undertone_fit(colour, undertone)
        + 0.30 * contrast_score(colour, skin_lightness)
        + 0.15 * depth_fit(colour, skin_lightness)
    )


def _reason(colour: Colour, undertone: str | None, skin_lightness: float | None) -> str:
    parts = []
    if undertone is not None and undertone_fit(colour, undertone) >= 0.85:
        parts.append(f"Flatters {undertone} undertones")
    if skin_lightness is not None:
        if contrast_score(colour, skin_lightness) >= 0.8:
            parts.append("contrasts well with your skin tone")
        elif abs(colour.lightness - skin_lightness) < 10:
            parts.append("close to your skin tone, so pair it with a contrasting piece")
        if depth_fit(colour, skin_lightness) >= 0.95:
            parts.append(f"{colour.family} shades suit your skin depth")
    if not parts:
        return "A versatile choice"
    text = "; ".join(parts)
    return text[0].upper() + text[1:]


def _entry(colour: Colour, undertone, skin_lightness) -> PaletteColour:
    return PaletteColour(colour.name, colour.hex, _reason(colour, undertone, skin_lightness))


def ranked_colours(undertone: str | None, skin_hex: str | None):
    """All palette colours with scores, best first. Ties are broken by name so results are stable."""
    light = srgb_lightness(skin_hex) if valid_hex(skin_hex) else None
    scored = [(score_colour(c, undertone, light), c) for c in PALETTE]
    scored.sort(key=lambda pair: (-pair[0], pair[1].name))
    return scored, light


def build_palette(undertone: str | None, skin_hex: str | None):
    """Returns (display palette, ranked non-neutral colours, ranked neutral colours)."""
    scored, light = ranked_colours(undertone, skin_hex)
    non_neutral = [c for _, c in scored if c.family != "neutral"]
    neutrals = [c for _, c in scored if c.family == "neutral"]
    best = tuple(_entry(c, undertone, light) for c in non_neutral[:8])
    neutral_view = tuple(_entry(c, undertone, light) for c in neutrals[:5])
    sparingly: tuple[PaletteColour, ...] = ()
    if undertone is not None:
        sparingly = tuple(
            PaletteColour(
                c.name,
                c.hex,
                "May look flat or harsh against your undertone. Fine if you love it: "
                "try it away from your face or with a neutral.",
            )
            for c in reversed(non_neutral[-3:])
        )
    return Palette(best, neutral_view, sparingly), non_neutral, neutrals


def metal_for(undertone: str | None) -> Colour:
    return SILVER if undertone == "cool" else GOLD