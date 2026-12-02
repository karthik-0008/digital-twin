# =====================================================================
# setup-sprint6.ps1
# Sprint 6: fashion recommendations (colour palette, outfit ideas, styling tips) and the
# skin undertone quiz. Adds one database table (skin_profiles) via alembic upgrade head.
# No new libraries are needed.
#
# HOW TO RUN (PowerShell, from the project root = folder containing backend and frontend):
#   powershell -ExecutionPolicy Bypass -File .\setup-sprint6.ps1
# Safe to run again: files are overwritten.
# =====================================================================
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root "backend")) -or -not (Test-Path (Join-Path $root "frontend"))) {
  throw "Run this from the project root (the folder that contains backend and frontend)."
}
if (-not (Test-Path (Join-Path $root "backend\alembic\versions\0003_avatars.py"))) {
  throw "Sprint 5 files not found. Run setup-sprint5.ps1 first."
}
Write-Host "Project root: $root" -ForegroundColor Cyan

function W($p, $c) {
  $full = Join-Path $root $p
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding $false))
}

Write-Host "[1/6] Writing project files..." -ForegroundColor Cyan
W "README.md" @'
# Digital Twin & Lifestyle Styling Platform

Status
- Sprints 0-5: avatar studio, login, profile, measurements, preferences, saved avatars, dashboard (done)
- Sprint 6: fashion recommendations: palette, outfits, styling tips (this sprint)
- Planned, not implemented: skincare, virtual try-on, shopping and price comparison

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m alembic upgrade head
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.
'@

W "backend\alembic\versions\0004_skin_profiles.py" @'
"""skin profiles (undertone)

Revision ID: 0004
Revises: 0003
Create Date: 2026-12-01
"""
import sqlalchemy as sa
from alembic import op

revision = "0004"
down_revision = "0003"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "skin_profiles",
        sa.Column("user_id", sa.Uuid(), primary_key=True),
        sa.Column("undertone", sa.String(10), nullable=True),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.Column(
            "updated_at", sa.DateTime(timezone=True), server_default=sa.text("now()"), nullable=False
        ),
        sa.ForeignKeyConstraint(["user_id"], ["auth.users.id"], ondelete="CASCADE"),
        sa.CheckConstraint(
            "undertone IS NULL OR undertone IN ('cool', 'warm', 'neutral')",
            name="ck_skin_profiles_undertone",
        ),
    )
    op.execute("ALTER TABLE skin_profiles ENABLE ROW LEVEL SECURITY")


def downgrade() -> None:
    op.drop_table("skin_profiles")
'@

W "backend\app\api\v1\fashion.py" @'
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.auth import AuthUser, get_current_user
from app.db.session import get_db
from app.schemas.fashion import (
    RecommendationOut,
    RecommendationRequest,
    SkinProfileIn,
    SkinProfileOut,
)
from app.services import fashion as fashion_service

router = APIRouter(tags=["fashion"])


@router.post("/fashion/recommendations", response_model=RecommendationOut)
def recommendations(
    data: RecommendationRequest,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return fashion_service.recommend(db, user, data)


@router.get("/skin-profile", response_model=SkinProfileOut)
def read_skin_profile(user: AuthUser = Depends(get_current_user), db: Session = Depends(get_db)):
    return fashion_service.get_skin_profile(db, user)


@router.put("/skin-profile", response_model=SkinProfileOut)
def write_skin_profile(
    data: SkinProfileIn,
    user: AuthUser = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    return fashion_service.save_skin_profile(db, user, data.undertone)
'@

W "backend\app\api\v1\router.py" @'
from fastapi import APIRouter

from app.api.v1 import avatars, consents, fashion, health, me, measurements, preferences, profile

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(me.router)
api_router.include_router(profile.router)
api_router.include_router(consents.router)
api_router.include_router(measurements.router)
api_router.include_router(preferences.router)
api_router.include_router(avatars.router)
api_router.include_router(fashion.router)
'@

W "backend\app\engines\__init__.py" @'
"""Rule-based engines (no AI model, no database). Pure functions that are easy to test."""
'@

W "backend\app\engines\fashion\__init__.py" @'
"""Fashion recommendation rules."""
'@

W "backend\app\engines\fashion\catalog.py" @'
"""The garment catalogue and its style rules, as plain data.

formality: 0 very casual ... 4 very formal
warmth:    0 very light ... 3 heavy
tier:      1 budget ... 4 premium (rough price level, replaced by real prices in Sprint 9)
audience:  any | feminine | masculine  (how the garment is conventionally sold; never assumed
           for a person. The person chooses what to be shown.)
boosts:    small positive nudges (never penalties) for body shapes or heights. Optional.
"""
from dataclasses import dataclass, field

CATEGORY_LABELS = {
    "shirts": "Shirts",
    "t_shirts": "T-shirts",
    "trousers": "Trousers",
    "jeans": "Jeans",
    "jackets": "Jackets",
    "dresses": "Dresses",
    "ethnic_wear": "Ethnic wear",
    "western_wear": "Western wear",
    "footwear": "Footwear",
    "accessories": "Accessories",
}
CATEGORY_ORDER = tuple(CATEGORY_LABELS)

SLOT_ROLE = {
    "top": "statement",
    "onepiece": "statement",
    "bottom": "base",
    "outer": "base",
    "footwear": "footwear",
    "accessory": "accent",
}


@dataclass(frozen=True)
class Garment:
    id: str
    name: str
    category: str
    slot: str  # top | bottom | onepiece | outer | footwear | accessory
    occasions: frozenset
    formality: int
    warmth: int
    audience: str
    styles: frozenset
    tier: int
    boosts: dict = field(default_factory=dict)
    role: str = ""
    fixed_colour: str | None = None
    metal: bool = False
    western_only: bool = False  # never paired with ethnic wear


def g(id_, name, category, slot, occasions, formality, warmth, audience, styles, tier, **extra):
    boosts = extra.pop("boosts", {})
    role = extra.pop("role", SLOT_ROLE[slot])
    return Garment(
        id_,
        name,
        category,
        slot,
        frozenset(occasions.split()),
        formality,
        warmth,
        audience,
        frozenset(styles.split()),
        tier,
        boosts,
        role,
        extra.pop("fixed", None),
        extra.pop("metal", False),
        extra.pop("western", False),
    )


CATALOG: tuple[Garment, ...] = (
    # ---------------- tops ----------------
    g("tshirt_crew", "Crew-neck t-shirt", "t_shirts", "top", "casual sports", 0, 1, "any", "casual minimalist streetwear sporty", 1),
    g("tshirt_oversized", "Oversized t-shirt", "t_shirts", "top", "casual", 0, 1, "any", "streetwear casual", 1),
    g("polo", "Polo shirt", "t_shirts", "top", "casual work", 1, 1, "any", "smart_casual casual minimalist", 2),
    g("sports_tee", "Performance t-shirt", "t_shirts", "top", "sports", 0, 0, "any", "sporty", 1),
    g("sports_top", "Racerback sports top", "t_shirts", "top", "sports", 0, 0, "feminine", "sporty", 1),
    g("hoodie", "Hoodie", "t_shirts", "top", "casual sports", 0, 2, "any", "streetwear casual sporty", 2),
    g("oxford", "Oxford shirt", "shirts", "top", "casual work", 2, 1, "any", "smart_casual formal minimalist", 2),
    g("formal_shirt", "Formal shirt", "shirts", "top", "work wedding party", 3, 1, "any", "formal smart_casual", 2),
    g("linen_shirt", "Linen shirt", "shirts", "top", "casual work party", 1, 0, "any", "casual smart_casual minimalist", 2),
    g("resort_shirt", "Printed resort shirt", "shirts", "top", "casual party", 1, 0, "any", "casual party streetwear", 2),
    g("satin_shirt", "Satin shirt", "shirts", "top", "party work", 2, 0, "any", "party smart_casual", 3),
    g("tailored_blouse", "Tailored blouse", "shirts", "top", "work party wedding", 3, 1, "feminine", "formal smart_casual", 3),
    g("wrap_top", "Wrap top", "western_wear", "top", "casual work party", 2, 1, "feminine", "smart_casual casual party", 2,
      boosts={"pear": 0.06, "apple": 0.08, "hourglass": 0.05}),
    g("knit_sweater", "Knit sweater", "western_wear", "top", "casual work", 1, 3, "any", "casual smart_casual minimalist", 2),
    g("kurta_short", "Short kurta", "ethnic_wear", "top", "casual work wedding party", 2, 1, "any", "ethnic smart_casual", 2),
    g("kurti", "Kurti", "ethnic_wear", "top", "casual work", 1, 1, "feminine", "ethnic casual", 1),
    g("festive_kurta", "Embroidered festive kurta", "ethnic_wear", "top", "wedding party", 3, 1, "any", "ethnic party", 3),
    # ---------------- bottoms ----------------
    g("jeans_straight", "Straight-fit jeans", "jeans", "bottom", "casual party work", 1, 2, "any", "casual streetwear smart_casual", 2),
    g("jeans_slim", "Slim-fit jeans", "jeans", "bottom", "casual party", 1, 2, "any", "casual smart_casual streetwear", 2),
    g("jeans_wide", "Wide-leg jeans", "jeans", "bottom", "casual party", 0, 2, "any", "streetwear casual", 2),
    g("jeans_high", "High-waisted jeans", "jeans", "bottom", "casual party", 1, 2, "any", "casual minimalist", 2,
      boosts={"hourglass": 0.05, "pear": 0.04, "short": 0.05}),
    g("chinos", "Chinos", "trousers", "bottom", "casual work", 2, 1, "any", "smart_casual minimalist", 2),
    g("linen_trousers", "Linen trousers", "trousers", "bottom", "casual work party", 2, 0, "any", "smart_casual minimalist casual", 2),
    g("tailored_trousers", "Tailored trousers", "trousers", "bottom", "work wedding party", 3, 1, "any", "formal minimalist smart_casual", 3),
    g("wool_trousers", "Wool-blend trousers", "trousers", "bottom", "work party wedding", 3, 3, "any", "formal minimalist", 3),
    g("wide_trousers", "Wide-leg trousers", "trousers", "bottom", "work party casual", 2, 1, "any", "minimalist smart_casual", 2,
      boosts={"pear": 0.06, "tall": 0.04}),
    g("shorts", "Shorts", "trousers", "bottom", "casual sports", 0, 0, "any", "casual sporty", 1),
    g("joggers", "Joggers", "trousers", "bottom", "casual sports", 0, 1, "any", "sporty streetwear casual", 1),
    g("track_pants", "Track pants", "trousers", "bottom", "sports", 0, 1, "any", "sporty", 1),
    g("leggings", "Sports leggings", "trousers", "bottom", "sports", 0, 1, "any", "sporty", 1),
    g("midi_skirt", "Midi skirt", "western_wear", "bottom", "casual work party", 2, 1, "feminine", "smart_casual casual", 2,
      boosts={"hourglass": 0.05, "pear": 0.06, "apple": 0.04}),
    g("palazzo", "Palazzo pants", "ethnic_wear", "bottom", "casual work wedding party", 2, 1, "feminine", "ethnic", 2),
    g("churidar", "Churidar or pyjama", "ethnic_wear", "bottom", "casual work wedding party", 2, 1, "any", "ethnic", 2),
    g("dhoti_pants", "Dhoti pants", "ethnic_wear", "bottom", "casual wedding party", 2, 1, "any", "ethnic party", 2),
    # ---------------- one-piece outfits and sets ----------------
    g("saree", "Saree with blouse", "ethnic_wear", "onepiece", "wedding party work", 3, 1, "feminine", "ethnic party", 3,
      boosts={"hourglass": 0.05, "pear": 0.05, "tall": 0.04}),
    g("lehenga", "Lehenga set", "ethnic_wear", "onepiece", "wedding party", 4, 2, "feminine", "ethnic party", 4,
      boosts={"pear": 0.08, "hourglass": 0.06, "apple": 0.05}),
    g("anarkali", "Anarkali suit", "ethnic_wear", "onepiece", "wedding party work", 3, 1, "feminine", "ethnic party", 3,
      boosts={"apple": 0.08, "pear": 0.08, "hourglass": 0.05}),
    g("salwar_suit", "Salwar suit", "ethnic_wear", "onepiece", "casual work wedding", 2, 1, "feminine", "ethnic casual", 2),
    g("kurta_palazzo", "Kurta with palazzo set", "ethnic_wear", "onepiece", "casual work party", 2, 1, "feminine", "ethnic smart_casual", 2),
    g("kurta_set", "Kurta and pyjama set", "ethnic_wear", "onepiece", "casual wedding party work", 3, 1, "masculine", "ethnic", 3),
    g("long_kurta_set", "Long kurta set", "ethnic_wear", "onepiece", "casual work wedding party", 2, 1, "any", "ethnic smart_casual", 3,
      boosts={"tall": 0.05}),
    g("sherwani", "Sherwani set", "ethnic_wear", "onepiece", "wedding", 4, 2, "masculine", "ethnic formal party", 4, role="statement"),
    g("a_line_dress", "A-line dress", "dresses", "onepiece", "casual work party", 2, 1, "feminine", "casual smart_casual party", 2,
      boosts={"pear": 0.08, "hourglass": 0.06, "apple": 0.08}),
    g("wrap_dress", "Wrap dress", "dresses", "onepiece", "casual work party", 2, 1, "feminine", "smart_casual party", 3,
      boosts={"hourglass": 0.06, "apple": 0.08, "pear": 0.06}),
    g("shirt_dress", "Shirt dress", "dresses", "onepiece", "casual work", 2, 1, "feminine", "smart_casual minimalist", 2,
      boosts={"rectangle": 0.05}),
    g("maxi_dress", "Maxi dress", "dresses", "onepiece", "casual party wedding", 2, 0, "feminine", "casual party", 3,
      boosts={"tall": 0.05}),
    g("slip_dress", "Slip dress", "dresses", "onepiece", "party", 2, 0, "feminine", "party minimalist", 3),
    g("jumpsuit", "Jumpsuit", "dresses", "onepiece", "party work casual", 2, 1, "feminine", "party smart_casual", 3),
    g("two_piece_suit", "Two-piece suit", "western_wear", "onepiece", "work wedding party", 4, 2, "any", "formal", 4, role="base"),
    g("coord_set", "Co-ord set", "western_wear", "onepiece", "casual party work", 2, 1, "any", "smart_casual party minimalist", 3),
    # ---------------- outerwear ----------------
    g("blazer", "Blazer", "jackets", "outer", "work party wedding casual", 3, 2, "any", "formal smart_casual minimalist", 3,
      role="base", boosts={"pear": 0.08, "hourglass": 0.03}),
    g("overshirt", "Light overshirt", "shirts", "outer", "casual work", 1, 1, "any", "casual smart_casual", 2, role="base"),
    g("denim_jacket", "Denim jacket", "jackets", "outer", "casual party", 1, 2, "any", "casual streetwear", 2, fixed="Denim blue"),
    g("bomber", "Bomber jacket", "jackets", "outer", "casual", 0, 2, "any", "streetwear casual", 3),
    g("leather_jacket", "Leather jacket", "jackets", "outer", "party casual", 1, 2, "any", "streetwear party", 4, fixed="Black"),
    g("long_coat", "Long coat", "jackets", "outer", "work casual party", 3, 3, "any", "formal minimalist", 4),
    g("puffer", "Puffer jacket", "jackets", "outer", "casual sports", 0, 3, "any", "casual sporty streetwear", 3),
    g("cardigan", "Cardigan", "western_wear", "outer", "casual work", 1, 2, "any", "casual smart_casual minimalist", 2, role="statement"),
    g("windcheater", "Light windcheater", "jackets", "outer", "sports casual", 0, 1, "any", "sporty casual", 2),
    g("nehru_jacket", "Nehru jacket", "ethnic_wear", "outer", "work wedding party", 3, 2, "any", "ethnic formal", 3, role="statement"),
    g("shawl", "Shawl or stole", "ethnic_wear", "outer", "work wedding party casual", 3, 2, "any", "ethnic", 2, role="statement"),
    # ---------------- footwear ----------------
    g("white_sneakers", "White sneakers", "footwear", "footwear", "casual party work", 1, 1, "any", "casual streetwear minimalist smart_casual", 2, fixed="White"),
    g("canvas_shoes", "Canvas shoes", "footwear", "footwear", "casual", 0, 1, "any", "casual streetwear", 1),
    g("running_shoes", "Running shoes", "footwear", "footwear", "sports", 0, 1, "any", "sporty", 2),
    g("loafers", "Loafers", "footwear", "footwear", "work party casual wedding", 2, 1, "any", "smart_casual formal minimalist", 2),
    g("leather_shoes", "Leather formal shoes", "footwear", "footwear", "work wedding party", 3, 1, "any", "formal", 3),
    g("chelsea_boots", "Chelsea boots", "footwear", "footwear", "casual party work", 2, 2, "any", "smart_casual streetwear", 3),
    g("flat_sandals", "Flat sandals", "footwear", "footwear", "casual party", 1, 0, "any", "casual", 1),
    g("block_heels", "Block heels", "footwear", "footwear", "party work wedding", 3, 1, "feminine", "party formal", 2),
    g("ballet_flats", "Ballet flats", "footwear", "footwear", "work casual party", 2, 1, "feminine", "smart_casual minimalist", 2),
    g("juttis", "Juttis or mojaris", "footwear", "footwear", "casual work wedding party", 2, 0, "any", "ethnic", 2),
    g("kolhapuri", "Kolhapuri chappals", "footwear", "footwear", "casual wedding", 1, 0, "any", "ethnic casual", 1),
    # ---------------- accessories ----------------
    g("watch", "Watch", "accessories", "accessory", "casual work party wedding sports", 2, 1, "any", "minimalist smart_casual formal sporty", 2, metal=True),
    g("sunglasses", "Sunglasses", "accessories", "accessory", "casual party sports", 1, 0, "any", "casual streetwear", 2),
    g("belt", "Leather belt", "accessories", "accessory", "work casual party wedding", 2, 1, "any", "formal smart_casual", 1, western=True),
    g("tote", "Tote or crossbody bag", "accessories", "accessory", "casual work", 1, 1, "any", "casual minimalist", 2),
    g("cap", "Cap", "accessories", "accessory", "casual sports", 0, 1, "any", "streetwear sporty casual", 1),
    g("scarf", "Scarf", "accessories", "accessory", "casual work", 1, 2, "any", "casual smart_casual", 1),
    g("stud_jewellery", "Simple jewellery", "accessories", "accessory", "casual work party wedding", 2, 1, "any", "minimalist smart_casual", 2, metal=True),
    g("statement_jewellery", "Statement jewellery", "accessories", "accessory", "party wedding", 4, 1, "any", "party ethnic", 3, metal=True),
    g("dupatta", "Dupatta", "ethnic_wear", "accessory", "casual work wedding party", 2, 1, "feminine", "ethnic", 2),
    g("pocket_square", "Pocket square", "accessories", "accessory", "work wedding party", 3, 1, "any", "formal", 1, western=True),
    g("fitness_band", "Fitness band", "accessories", "accessory", "sports", 0, 1, "any", "sporty", 2),
)

BY_ID = {item.id: item for item in CATALOG}
assert len(BY_ID) == len(CATALOG), "duplicate garment id"
'@

W "backend\app\engines\fashion\colors.py" @'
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
'@

W "backend\app\engines\fashion\engine.py" @'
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
'@

W "backend\app\engines\fashion\outfits.py" @'
"""Builds complete outfits from scored garments and gives each piece a colour."""
from itertools import product

from app.engines.fashion.colors import BY_NAME, Colour, metal_for
from app.engines.fashion.scoring import OCCASION_LABELS
from app.engines.fashion.types import FashionInputs, Outfit, Piece

LIMIT = 5
FOOTWEAR_PREFERENCE = ("Brown", "Black", "White", "Beige", "Navy", "Camel", "Grey")
SPORTS_FOOTWEAR_PREFERENCE = ("White", "Black", "Grey", "Navy")


def _audience(pieces: list):
    """None if the pieces cannot be worn together as one conventional set, else the label."""
    groups = {p.item.audience for p in pieces if p.item.audience != "any"}
    if len(groups) > 1:
        return None
    if not groups:
        return "unisex"
    return "womenswear" if "feminine" in groups else "menswear"


def _spread(pieces: list) -> int:
    values = [p.item.formality for p in pieces if p.item.slot != "accessory"]
    return max(values) - min(values)


def _by_slot(scored: list) -> dict:
    slots: dict = {}
    for s in scored:
        slots.setdefault(s.item.slot, []).append(s)
    return slots


def _pick_extra(candidates: list, core: list, max_gap: float):
    """Best candidate that can be worn with the core pieces."""
    main = [p for p in core if p.item.slot in ("top", "onepiece")]
    anchor = main[0].item.formality if main else 2
    has_ethnic = any(
        p.item.category == "ethnic_wear" for p in core if p.item.slot in ("top", "bottom", "onepiece")
    )
    for c in candidates:
        if abs(c.item.formality - anchor) > max_gap:
            continue
        if c.item.category == "ethnic_wear" and not has_ethnic:
            continue  # a shawl, dupatta or Nehru jacket only goes with ethnic wear
        if c.item.western_only and has_ethnic:
            continue  # a belt or pocket square does not go with a kurta
        if _audience(core + [c]) is None:
            continue
        if c.item.slot != "accessory" and _spread(core + [c]) > 2:
            continue
        return c
    return None


def _outfit_score(core: list) -> float:
    weights = {"top": 2, "bottom": 2, "onepiece": 2, "footwear": 1, "outer": 1}
    total = sum(weights[p.item.slot] for p in core)
    mean = sum(p.score * weights[p.item.slot] for p in core) / total
    coherence = 1 - _spread(core) / 3
    bonus = 0.0
    tops = [p for p in core if p.item.slot == "top"]
    bottoms = [p for p in core if p.item.slot == "bottom"]
    if tops and bottoms:
        a, b = tops[0].item.styles, bottoms[0].item.styles
        if a | b:
            bonus = 0.05 * len(a & b) / len(a | b)
    return min(1.0, 0.75 * mean + 0.25 * coherence + bonus)


def _candidate_cores(slots: dict, inputs: FashionInputs):
    tops = slots.get("top", [])[:6]
    bottoms = slots.get("bottom", [])[:6]
    ones = slots.get("onepiece", [])[:6]
    feet = slots.get("footwear", [])[:5]

    cores = []
    for top, bottom, shoe in product(tops, bottoms, feet):
        if abs(top.item.formality - bottom.item.formality) > 1:
            continue
        if bottom.item.category == "ethnic_wear" and top.item.category != "ethnic_wear":
            continue  # ethnic bottoms go with an ethnic top; a kurta with jeans is fine
        core = [top, bottom, shoe]
        if _audience(core) is None or _spread(core) > 2:
            continue
        cores.append(core)
    for one, shoe in product(ones, feet):
        core = [one, shoe]
        if _audience(core) is None or _spread(core) > 2:
            continue
        cores.append(core)

    full = [(core, _outfit_score(core)) for core in cores]
    full.sort(key=lambda pair: (-pair[1], [p.item.id for p in pair[0]]))
    return full


def _select(full: list) -> list:
    """Top outfits with variety: at most one outfit per top or one-piece, two per bottom or shoe."""
    chosen: list = []
    for core, score in full:
        if len(chosen) == LIMIT:
            break
        primary = core[0].item.id
        if any(c[0][0].item.id == primary for c in chosen):
            continue
        bottoms = [p.item.id for p in core if p.item.slot == "bottom"]
        shoes = [p.item.id for p in core if p.item.slot == "footwear"]
        if bottoms and sum(1 for c in chosen if bottoms[0] in [p.item.id for p in c[0]]) >= 2:
            continue
        if sum(1 for c in chosen if shoes[0] in [p.item.id for p in c[0]]) >= 2:
            continue
        chosen.append((core, score))
    if len(chosen) < 3:  # tiny catalogues for a situation: relax the variety rules
        for pair in full:
            if len(chosen) == 3:
                break
            if pair not in chosen:
                chosen.append(pair)
    return chosen


# ---------------- colours ----------------


class _Pools:
    def __init__(self, inputs: FashionInputs, non_neutral: list, neutrals: list):
        occasion = inputs.occasion
        statement = [c for c in non_neutral if occasion in c.occasions]
        head = statement[:8]
        if inputs.weather == "hot":
            head = sorted(head, key=lambda c: -c.lightness)
        elif inputs.weather == "cold":
            head = sorted(head, key=lambda c: c.lightness)
        self.statement = head or [c for c in neutrals if occasion in c.occasions] or [BY_NAME["Charcoal"]]
        self.base = [c for c in neutrals if occasion in c.occasions] or [BY_NAME["Charcoal"]]
        self.metal = metal_for(inputs.undertone)
        self.occasion = occasion

    def pick_statement(self, idx: int, skip: tuple = ()) -> Colour:
        pool = [c for c in self.statement if c.name not in skip] or self.statement
        return pool[idx % len(pool)]

    def pick_base(self, idx: int, against: Colour, skip: tuple = ()) -> Colour:
        pool = [c for c in self.base if c.name != against.name and c.name not in skip]
        contrasting = [c for c in pool if abs(c.lightness - against.lightness) >= 15]
        pool = contrasting or pool or self.base
        return pool[idx % min(3, len(pool))]

    def pick_footwear(self, avoid: tuple) -> Colour:
        order = SPORTS_FOOTWEAR_PREFERENCE if self.occasion == "sports" else FOOTWEAR_PREFERENCE
        for name in order:
            colour = BY_NAME[name]
            if self.occasion in colour.occasions and colour.name not in avoid:
                return colour
        return self.base[0]


def _colour_pieces(core: list, accessory, idx: int, pools: _Pools) -> list:
    statement = None
    colours: dict = {}
    # statement pieces first, so everything else can be chosen to go with them
    for p in core:
        if p.item.role == "statement" and p.item.slot in ("top", "onepiece"):
            statement = pools.pick_statement(idx)
            colours[p.item.id] = BY_NAME[p.item.fixed_colour] if p.item.fixed_colour else statement
    anchor = statement or pools.pick_statement(idx)

    base_taken: list = []
    for p in core:
        if p.item.id in colours:
            continue
        if p.item.fixed_colour:
            colours[p.item.id] = BY_NAME[p.item.fixed_colour]
        elif p.item.role == "base" and p.item.slot == "onepiece":
            dark = [c for c in pools.base if c.lightness <= 40]
            colours[p.item.id] = (dark or pools.base)[idx % len(dark or pools.base)]
        elif p.item.role == "base":
            colour = pools.pick_base(idx, anchor, tuple(base_taken))
            base_taken.append(colour.name)
            colours[p.item.id] = colour
        elif p.item.role == "statement":
            colours[p.item.id] = pools.pick_statement(idx + 1, (anchor.name,))
        elif p.item.role == "footwear":
            pass  # chosen below, once the bottom's colour is known
    bottom = next((colours[p.item.id] for p in core if p.item.slot == "bottom"), anchor)
    for p in core:
        if p.item.slot == "footwear" and p.item.id not in colours:
            colours[p.item.id] = pools.pick_footwear((bottom.name, anchor.name))
    shoe = next((colours[p.item.id] for p in core if p.item.slot == "footwear"), bottom)

    if accessory is not None:
        a = accessory.item
        if a.fixed_colour:
            colours[a.id] = BY_NAME[a.fixed_colour]
        elif a.metal:
            colours[a.id] = pools.metal
        elif a.id == "belt":
            colours[a.id] = shoe
        elif a.category == "ethnic_wear" or a.id in ("scarf", "pocket_square"):
            colours[a.id] = pools.pick_statement(idx + 2, (anchor.name,))
        else:
            colours[a.id] = pools.pick_base(idx, anchor)

    ordered = list(core) + ([accessory] if accessory is not None else [])
    pieces = []
    for p in ordered:
        colour = colours[p.item.id]
        pieces.append(Piece(p.item.slot, p.item.id, p.item.name, p.item.category, colour.name, colour.hex))
    return pieces


def _label(colour_name: str, item_name: str) -> str:
    """'Rust short kurta', but just 'White sneakers' when the name already says the colour."""
    if colour_name.split()[0].lower() in item_name.lower():
        return item_name
    return f"{colour_name} {item_name[0].lower()}{item_name[1:]}"


def build_outfits(scored: list, inputs: FashionInputs, non_neutral: list, neutrals: list) -> tuple:
    slots = _by_slot(scored)
    chosen = _select(_candidate_cores(slots, inputs))
    pools = _Pools(inputs, non_neutral, neutrals)
    accessories = slots.get("accessory", [])

    outers = slots.get("outer", [])
    needs_outer = inputs.weather == "cold" or (
        inputs.weather == "mild" and inputs.occasion in ("work", "wedding", "party")
    )
    outer_counts: dict = {}

    outfits = []
    used_accessories: list = []
    for idx, (core, score) in enumerate(chosen):
        if needs_outer:
            usable_outers = [o for o in outers if _pick_extra([o], core, 1.5) is not None]
            fresh = [o for o in usable_outers if outer_counts.get(o.item.id, 0) == 0]
            seldom = [o for o in usable_outers if outer_counts.get(o.item.id, 0) < 2]
            outer = (fresh or seldom or usable_outers or [None])[0]
            if outer is not None:
                outer_counts[outer.item.id] = outer_counts.get(outer.item.id, 0) + 1
                core = core + [outer]
        usable = [a for a in accessories if _pick_extra([a], core, 2) is not None]
        fresh = [a for a in usable if a.item.id not in used_accessories]
        accessory = (fresh or usable or [None])[0]
        if accessory is not None:
            used_accessories.append(accessory.item.id)

        pieces = _colour_pieces(core, accessory, idx, pools)
        everything = core + ([accessory] if accessory is not None else [])
        audience = _audience(everything) or "unisex"

        reasons: list = []
        for p in core:
            for r in p.reasons:
                if r not in reasons:
                    reasons.append(r)
        reasons = reasons[:3]
        if _spread(core) <= 1:
            reasons.append("Every piece is at a similar dress level, so the look feels put together")
        if inputs.undertone:
            reasons.append(f"Colours chosen to suit {inputs.undertone} undertones")
        if not reasons:
            reasons.append(f"A balanced outfit for {OCCASION_LABELS[inputs.occasion]}")

        summary = ", ".join(_label(p.colour_name, p.name) for p in pieces)
        main = core[0].item
        outfits.append(
            Outfit(
                name=f"{main.name} look",
                summary=summary,
                audience=audience,
                pieces=tuple(pieces),
                reasons=tuple(reasons),
                score=round(score, 3),
            )
        )
    return tuple(outfits)
'@

W "backend\app\engines\fashion\scoring.py" @'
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
'@

W "backend\app\engines\fashion\shapes.py" @'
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
'@

W "backend\app\engines\fashion\tips.py" @'
"""Short, optional styling tips. Always suggestions, never rules."""
from app.engines.fashion.colors import skin_depth, srgb_lightness, valid_hex
from app.engines.fashion.types import FashionInputs

METAL_TIPS = {
    "warm": "Gold-toned jewellery and watches tend to suit warm undertones.",
    "cool": "Silver-toned jewellery and watches tend to suit cool undertones.",
    "neutral": "Both gold and silver tend to work with neutral undertones, so choose what you like.",
}

DEPTH_TIPS = {
    "deep": "Rich, saturated colours stand out beautifully on deeper skin tones. Pair them with a lighter neutral for contrast.",
    "medium": "You can wear a wide range of colours. Contrast between your top and bottom adds interest.",
    "light": "Deep jewel tones and soft pastels both work well. Colours very close to your skin tone can look flat, so add contrast.",
}

OCCASION_TIPS = {
    "casual": "Build the outfit around one statement piece and keep everything else simple.",
    "work": "Breathable fabrics and a clean fit matter most. One structured layer instantly looks polished.",
    "party": "Pick one eye-catching element, such as a colour, a texture or jewellery, rather than all three.",
    "wedding": "In many Indian wedding traditions guests avoid black and plain white, and rich colours or ethnic wear are usually welcome. Check the family's customs.",
    "sports": "Choose breathable, stretchy fabrics and supportive footwear.",
}

WEATHER_TIPS = {
    "hot": "Light, loose natural fabrics such as cotton and linen keep you comfortable.",
    "mild": "Layers you can add or remove work best.",
    "cold": "Layer thin pieces under a warm outer layer rather than relying on one heavy item.",
}

SHAPE_TIPS = {
    "hourglass": "Optional: pieces that define the waist, such as belts or wrap styles, can show off your proportions.",
    "pear": "Optional: structured shoulders or lighter tops can balance proportions, if that is the look you want.",
    "apple": "Optional: open necklines and A-line or empire cuts are comfortable choices.",
    "inverted_triangle": "Optional: fuller skirts or wide-leg trousers can balance broader shoulders, if you like that effect.",
    "rectangle": "Optional: layering, belts or peplum details can create shape, or keep clean lines for a minimal look.",
    "athletic": "Optional: tailored fits show off your build.",
}

HEIGHT_TIPS = {
    "tall": "Longer layers and maxi lengths work well on taller frames.",
    "short": "High-waisted bottoms and single-colour looks can make an outfit look longer, if you like that effect.",
}


def build_tips(inputs: FashionInputs, shape: str | None, band: str | None) -> tuple:
    tips = []
    if inputs.undertone in METAL_TIPS:
        tips.append(METAL_TIPS[inputs.undertone])
    if valid_hex(inputs.skin_hex):
        tips.append(DEPTH_TIPS[skin_depth(srgb_lightness(inputs.skin_hex))])
    tips.append(OCCASION_TIPS[inputs.occasion])
    tips.append(WEATHER_TIPS[inputs.weather])
    if shape in SHAPE_TIPS:
        tips.append(SHAPE_TIPS[shape])
    if band in HEIGHT_TIPS:
        tips.append(HEIGHT_TIPS[band])
    if inputs.budget_max is not None:
        tips.append("Spend more on the pieces you wear most, such as shoes and a good fit, and less on trends.")
    tips.append("These are ideas, not rules. Wear what makes you feel good.")
    return tuple(tips)
'@

W "backend\app\engines\fashion\types.py" @'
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
'@

W "backend\app\models\__init__.py" @'
"""Database models. Import them here so Base.metadata knows every table."""
from app.models.avatar import Avatar, AvatarVersion
from app.models.consent import Consent
from app.models.preferences import Preferences
from app.models.profile import Profile
from app.models.skin_profile import SkinProfile

__all__ = ["Avatar", "AvatarVersion", "Consent", "Preferences", "Profile", "SkinProfile"]
'@

W "backend\app\models\skin_profile.py" @'
import uuid
from datetime import datetime

from sqlalchemy import DateTime, String, Uuid, func
from sqlalchemy.orm import Mapped, mapped_column

from app.db.base import Base


class SkinProfile(Base):
    """Skin information the person chose to save. For now only the undertone result (never the
    quiz answers). Skincare fields arrive in a later sprint. user_id = auth.users.id."""

    __tablename__ = "skin_profiles"

    user_id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True)
    undertone: Mapped[str | None] = mapped_column(String(10), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )
'@

W "backend\app\repositories\skin_profiles.py" @'
import uuid

from sqlalchemy import delete as sa_delete
from sqlalchemy.orm import Session

from app.models.skin_profile import SkinProfile


def get_skin_profile(db: Session, user_id: uuid.UUID) -> SkinProfile | None:
    return db.get(SkinProfile, user_id)


def set_undertone(db: Session, user_id: uuid.UUID, undertone: str | None) -> SkinProfile:
    row = db.get(SkinProfile, user_id)
    if row is None:
        row = SkinProfile(user_id=user_id)
        db.add(row)
    row.undertone = undertone
    db.commit()
    db.refresh(row)
    return row


def delete_skin_profile(db: Session, user_id: uuid.UUID) -> None:
    db.execute(sa_delete(SkinProfile).where(SkinProfile.user_id == user_id))
    db.commit()
'@

W "backend\app\schemas\fashion.py" @'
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
'@

W "backend\app\services\accounts.py" @'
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
'@

W "backend\app\services\fashion.py" @'
from dataclasses import asdict

from sqlalchemy.orm import Session

from app.core.auth import AuthUser
from app.core.errors import AppError
from app.engines.fashion.engine import recommend as run_engine
from app.engines.fashion.types import BodyInfo, FashionInputs
from app.models.avatar import Avatar
from app.repositories import avatars as avatars_repo
from app.repositories import preferences as preferences_repo
from app.repositories import profiles as profiles_repo
from app.repositories import skin_profiles as skin_repo
from app.schemas.fashion import (
    RecommendationOut,
    RecommendationRequest,
    SkinProfileOut,
)
from app.services.profiles import require_consent


def get_skin_profile(db: Session, user: AuthUser) -> SkinProfileOut:
    row = skin_repo.get_skin_profile(db, user.id)
    return SkinProfileOut(undertone=row.undertone if row else None)


def save_skin_profile(db: Session, user: AuthUser, undertone: str | None) -> SkinProfileOut:
    require_consent(db, user)
    row = skin_repo.set_undertone(db, user.id, undertone)
    return SkinProfileOut(undertone=row.undertone)


def _avatar_facts(avatar: Avatar | None):
    """Skin tone, proportions and height from the avatar. Weight is deliberately not read."""
    if avatar is None:
        return None, None, None
    try:
        params = avatar.params
        b = params["body"]
        body = BodyInfo(
            shoulder_cm=float(b["shoulder_cm"]),
            chest_cm=float(b["chest_cm"]),
            waist_cm=float(b["waist_cm"]),
            hip_cm=float(b["hip_cm"]),
            body_shape=str(b.get("body_shape", "custom")),
        )
        return body, str(params["appearance"]["skin_tone"]), float(b["height_cm"])
    except (KeyError, TypeError, ValueError):
        return None, None, None


def recommend(db: Session, user: AuthUser, data: RecommendationRequest) -> RecommendationOut:
    require_consent(db, user)

    if data.avatar_id is not None:
        avatar = avatars_repo.get_avatar(db, user.id, data.avatar_id)
        if avatar is None:
            raise AppError("avatar_not_found", "Avatar not found", 404)
    else:
        avatar = next((a for a in avatars_repo.list_avatars(db, user.id) if a.is_active), None)

    body, skin_hex, avatar_height = _avatar_facts(avatar)
    profile = profiles_repo.get_profile(db, user.id)
    prefs = preferences_repo.get_preferences(db, user.id)
    skin = skin_repo.get_skin_profile(db, user.id)

    height = profile.height_cm if profile and profile.height_cm else avatar_height

    inputs = FashionInputs(
        occasion=data.occasion,
        weather=data.weather,
        focus=data.focus,
        undertone=skin.undertone if skin else None,
        skin_hex=skin_hex,
        body=body,
        height_cm=height,
        styles=tuple(prefs.clothing_styles) if prefs else (),
        categories=tuple(prefs.categories) if prefs else (),
        budget_min=prefs.budget_min if prefs else None,
        budget_max=prefs.budget_max if prefs else None,
        currency=prefs.currency if prefs else "INR",
    )
    return RecommendationOut.model_validate(asdict(run_engine(inputs)))
'@

W "backend\tests\test_db_integration.py" @'
import os

import pytest
from sqlalchemy import text

from app.core.config import get_settings
from app.db.session import get_engine

needs_db = pytest.mark.skipif(
    os.getenv("RUN_DB_TESTS") != "1",
    reason="set RUN_DB_TESTS=1 to run against the real database",
)


def _query(sql: str):
    url = get_settings().sqlalchemy_url
    assert url, "DATABASE_URL is not set"
    with get_engine(url).connect() as conn:
        return list(conn.execute(text(sql)))


@needs_db
def test_tables_exist_with_row_level_security():
    rows = _query(
        "select relname, relrowsecurity from pg_class "
        "where relname in ('profiles', 'consents', 'preferences', 'avatars', 'avatar_versions', 'skin_profiles') "
        "and relnamespace = 'public'::regnamespace"
    )
    found = {row[0]: row[1] for row in rows}
    assert found == {
        "profiles": True,
        "consents": True,
        "preferences": True,
        "avatars": True,
        "avatar_versions": True,
        "skin_profiles": True,
    }


@needs_db
def test_profiles_has_measurement_columns():
    rows = _query(
        "select column_name from information_schema.columns "
        "where table_schema = 'public' and table_name = 'profiles'"
    )
    assert {"height_cm", "weight_kg"} <= {row[0] for row in rows}


@needs_db
def test_database_allows_only_one_active_avatar_per_person():
    rows = _query(
        "select indexdef from pg_indexes "
        "where schemaname = 'public' and indexname = 'uq_avatars_one_active'"
    )
    assert rows, "partial unique index is missing"
    definition = rows[0][0].upper()
    assert "UNIQUE" in definition and "WHERE" in definition
'@

W "backend\tests\test_fashion_api.py" @'
import copy

from sqlalchemy import func, select

from app.models.skin_profile import SkinProfile
from tests.conftest import CONSENT, USER_B, VALID_PROFILE
from tests.test_avatars_api import params as avatar_params

REQUEST = {"occasion": "casual", "weather": "mild"}


def consent(ctx, granted=True):
    ctx.client.post("/api/v1/consents", json=dict(CONSENT, granted=granted))


def ask(ctx, **overrides):
    return ctx.client.post("/api/v1/fashion/recommendations", json={**REQUEST, **overrides})


def make_avatar(ctx, name="Twin", skin_tone="#C68642", make_active=True, **body):
    p = avatar_params(**body)
    p["appearance"]["skin_tone"] = skin_tone
    r = ctx.client.post("/api/v1/avatars", json={"name": name, "params": p, "make_active": make_active})
    assert r.status_code == 201, r.text
    return r.json()


def set_undertone(ctx, value):
    r = ctx.client.put("/api/v1/skin-profile", json={"undertone": value})
    assert r.status_code == 200, r.text


# ---------------- skin profile ----------------


def test_skin_profile_is_empty_at_first(ctx):
    r = ctx.client.get("/api/v1/skin-profile")
    assert r.status_code == 200
    assert r.json() == {"undertone": None}


def test_saving_an_undertone_needs_consent(ctx):
    r = ctx.client.put("/api/v1/skin-profile", json={"undertone": "warm"})
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_undertone_roundtrip_change_and_clear(ctx):
    consent(ctx)
    for value in ("warm", "cool", "neutral", None):
        set_undertone(ctx, value)
        assert ctx.client.get("/api/v1/skin-profile").json() == {"undertone": value}


def test_invalid_skin_profile_bodies_are_rejected(ctx):
    consent(ctx)
    for body in ({"undertone": "green"}, {}, {"undertone": "warm", "skin_type": "dry"}, {"undertone": 5}):
        assert ctx.client.put("/api/v1/skin-profile", json=body).status_code == 422, body


def test_undertone_is_private_to_each_person(ctx):
    consent(ctx)
    set_undertone(ctx, "warm")
    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/skin-profile").json() == {"undertone": None}


# ---------------- recommendations ----------------


def test_recommendations_need_consent(ctx):
    r = ask(ctx)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_recommendations_work_with_nothing_saved(ctx):
    consent(ctx)
    r = ask(ctx)
    assert r.status_code == 200
    body = r.json()
    assert 3 <= len(body["outfits"]) <= 5
    assert body["palette"]["best"] and body["palette"]["neutrals"]
    assert body["tips"] and body["styles"]
    assert body["used"]["undertone"] is None and body["used"]["skin_tone_hex"] is None
    notes = " ".join(body["notes"]).lower()
    assert "undertone" in notes and "avatar" in notes
    assert body["rules_version"]


def test_every_outfit_is_complete_and_explained(ctx):
    consent(ctx)
    for occasion in ("casual", "work", "party", "wedding", "sports"):
        for weather in ("hot", "mild", "cold"):
            body = ask(ctx, occasion=occasion, weather=weather).json()
            for outfit in body["outfits"]:
                assert outfit["reasons"] and outfit["summary"]
                assert any(p["slot"] == "footwear" for p in outfit["pieces"])
                for piece in outfit["pieces"]:
                    assert piece["colour_hex"].startswith("#")


def test_saved_undertone_and_active_avatar_are_used(ctx):
    consent(ctx)
    make_avatar(ctx, skin_tone="#A0693F")
    set_undertone(ctx, "warm")
    warm = ask(ctx).json()
    assert warm["used"]["undertone"] == "warm"
    assert warm["used"]["skin_tone_hex"] == "#A0693F"
    assert not any("undertone has not" in n.lower() for n in warm["notes"])

    set_undertone(ctx, "cool")
    cool = ask(ctx).json()
    assert cool["used"]["undertone"] == "cool"
    assert [c["name"] for c in warm["palette"]["best"]] != [c["name"] for c in cool["palette"]["best"]]


def test_saved_preferences_and_budget_are_used(ctx):
    consent(ctx)
    prefs = {
        "clothing_styles": ["streetwear"],
        "categories": ["jeans", "t_shirts"],
        "budget_min": 300,
        "budget_max": 1500,
        "currency": "INR",
    }
    assert ctx.client.put("/api/v1/preferences", json=prefs).status_code == 200
    used = ask(ctx).json()["used"]
    assert used["styles"] == ["streetwear"]
    assert used["categories"] == ["jeans", "t_shirts"]
    assert (used["budget_min"], used["budget_max"], used["currency"]) == (300, 1500, "INR")


def test_profile_height_is_preferred_over_the_avatars(ctx):
    consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    make_avatar(ctx, height_cm=150)
    assert ask(ctx).json()["used"]["height_band"] == "short"
    ctx.client.put("/api/v1/measurements", json={"height_cm": 190, "weight_kg": 70})
    assert ask(ctx).json()["used"]["height_band"] == "tall"


def test_avatar_proportions_give_a_body_shape(ctx):
    consent(ctx)
    make_avatar(ctx, chest_cm=90, waist_cm=78, hip_cm=104, body_shape="custom")
    assert ask(ctx).json()["used"]["body_shape"] == "pear"


def test_a_specific_avatar_can_be_chosen(ctx):
    consent(ctx)
    first = make_avatar(ctx, name="A", skin_tone="#F1D3BC")
    make_avatar(ctx, name="B", skin_tone="#4B2E1E")
    assert ask(ctx).json()["used"]["skin_tone_hex"] == "#4B2E1E"
    assert ask(ctx, avatar_id=first["id"]).json()["used"]["skin_tone_hex"] == "#F1D3BC"


def test_unknown_or_foreign_avatar_is_not_found(ctx):
    consent(ctx)
    mine = make_avatar(ctx)
    assert ask(ctx, avatar_id="00000000-0000-0000-0000-000000000000").status_code == 404
    ctx.login(USER_B)
    consent(ctx)
    r = ask(ctx, avatar_id=mine["id"])
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "avatar_not_found"


def test_weight_and_bmi_never_change_the_answer(ctx):
    consent(ctx)
    light = make_avatar(ctx, name="Light", weight_kg=35, make_active=False)
    heavy = make_avatar(ctx, name="Heavy", weight_kg=160, make_active=False)
    a = ask(ctx, avatar_id=light["id"]).json()
    b = ask(ctx, avatar_id=heavy["id"]).json()
    assert a == b


def test_weight_and_bmi_cannot_be_sent(ctx):
    consent(ctx)
    for extra in ({"weight_kg": 80}, {"bmi": 31}, {"height_cm": 170}, {"anything": 1}):
        r = ask(ctx, **extra)
        assert r.status_code == 422, extra
        assert r.json()["error"]["code"] == "validation_error"


def test_invalid_choices_are_rejected(ctx):
    consent(ctx)
    for bad in ({"occasion": "gala"}, {"weather": "stormy"}, {"focus": "kids"}, {"avatar_id": "nope"}):
        assert ask(ctx, **bad).status_code == 422, bad
    assert ctx.client.post("/api/v1/fashion/recommendations", json={"weather": "hot"}).status_code == 422


def test_occasion_weather_and_focus_change_the_answer(ctx):
    consent(ctx)
    base = ask(ctx).json()["outfits"]
    assert ask(ctx, weather="cold").json()["outfits"] != base
    assert ask(ctx, occasion="wedding").json()["outfits"] != base
    assert ask(ctx, focus="womenswear").json()["outfits"] != ask(ctx, focus="menswear").json()["outfits"]


def test_the_same_request_gives_the_same_answer(ctx):
    consent(ctx)
    make_avatar(ctx)
    set_undertone(ctx, "neutral")
    assert ask(ctx, occasion="party").json() == ask(ctx, occasion="party").json()


def test_recommendations_need_a_signed_in_person(ctx):
    ctx.login(None)
    assert ask(ctx).status_code == 401


def test_deleting_the_account_removes_the_skin_profile(ctx, monkeypatch):
    monkeypatch.setattr("app.services.accounts.delete_auth_user", lambda user_id, settings: None)
    consent(ctx)
    set_undertone(ctx, "warm")
    assert ctx.client.delete("/api/v1/me").status_code == 200
    with ctx.session() as db:
        assert db.scalar(select(func.count()).select_from(SkinProfile)) == 0


def test_request_bodies_are_not_modified_by_the_server(ctx):
    consent(ctx)
    payload = copy.deepcopy(REQUEST)
    ask(ctx)
    assert payload == REQUEST
'@

W "backend\tests\test_fashion_engine.py" @'
"""Tests for the fashion rules. They need no database and no web framework."""
import itertools

from app.engines.fashion.catalog import BY_ID, CATALOG, CATEGORY_LABELS
from app.engines.fashion.colors import (
    BY_NAME,
    PALETTE,
    build_palette,
    metal_for,
    skin_depth,
    srgb_lightness,
)
from app.engines.fashion.engine import RULES_VERSION, recommend
from app.engines.fashion.scoring import MAX_BOOST, score_all
from app.engines.fashion.shapes import SHAPES, effective_shape, height_band, infer_body_shape
from app.engines.fashion.types import BodyInfo, FashionInputs

OCCASIONS = ("casual", "work", "party", "wedding", "sports")
WEATHERS = ("hot", "mild", "cold")
FOCUSES = ("all", "womenswear", "menswear")
UNDERTONES = (None, "warm", "cool", "neutral")


def make(**kw):
    base = dict(occasion="casual", weather="mild")
    base.update(kw)
    return FashionInputs(**base)


def body(shape="custom", chest=94, waist=80, hip=96, shoulder=44):
    return BodyInfo(shoulder_cm=shoulder, chest_cm=chest, waist_cm=waist, hip_cm=hip, body_shape=shape)


def piece_items(outfit):
    return [BY_ID[p.item_id] for p in outfit.pieces]


def core_items(outfit):
    return [i for i in piece_items(outfit) if i.slot != "accessory"]


# ---------------- catalogue sanity ----------------


def test_catalogue_is_well_formed():
    slots = {"top", "bottom", "onepiece", "outer", "footwear", "accessory"}
    for item in CATALOG:
        assert item.slot in slots, item.id
        assert item.category in CATEGORY_LABELS, item.id
        assert item.audience in ("any", "feminine", "masculine"), item.id
        assert 0 <= item.formality <= 4 and 0 <= item.warmth <= 3 and 1 <= item.tier <= 4, item.id
        assert item.occasions <= set(OCCASIONS), item.id
        assert all(v <= MAX_BOOST for v in item.boosts.values()), item.id
        if item.fixed_colour:
            assert item.fixed_colour in BY_NAME, item.id


def test_palette_is_well_formed():
    names = [c.name for c in PALETTE]
    assert len(names) == len(set(names))
    for c in PALETTE:
        assert len(c.hex) == 7 and c.hex.startswith("#")
        assert 0 <= c.lightness <= 100
        assert all(0 <= f <= 1 for f in c.fit)
        assert c.occasions <= set(OCCASIONS)


def test_lightness_matches_the_real_colour():
    assert abs(srgb_lightness("#000000")) < 0.5
    assert abs(srgb_lightness("#FFFFFF") - 100) < 0.5
    assert srgb_lightness("#F1D3BC") > srgb_lightness("#C68642") > srgb_lightness("#4B2E1E")
    assert skin_depth(srgb_lightness("#F1D3BC")) == "light"
    assert skin_depth(srgb_lightness("#4B2E1E")) == "deep"


# ---------------- every situation gets a good answer ----------------


def test_every_situation_gets_outfits():
    for occasion, weather, focus, undertone in itertools.product(OCCASIONS, WEATHERS, FOCUSES, UNDERTONES):
        inp = make(occasion=occasion, weather=weather, focus=focus, undertone=undertone, skin_hex="#C68642")
        rec = recommend(inp)
        assert len(rec.outfits) >= 3, (occasion, weather, focus)
        assert len(rec.outfits) <= 5
        assert rec.styles, (occasion, weather, focus)


def test_every_outfit_is_complete_and_explained():
    for occasion, weather, focus in itertools.product(OCCASIONS, WEATHERS, FOCUSES):
        rec = recommend(make(occasion=occasion, weather=weather, focus=focus, undertone="warm"))
        for outfit in rec.outfits:
            slots = [p.slot for p in outfit.pieces]
            assert "footwear" in slots, outfit.summary
            has_set = "onepiece" in slots
            has_pair = "top" in slots and "bottom" in slots
            assert has_set != has_pair, outfit.summary  # exactly one of the two shapes
            assert outfit.reasons, outfit.summary
            assert outfit.summary
            assert outfit.audience in ("unisex", "womenswear", "menswear")
            assert 0 < outfit.score <= 1


def test_outfit_pieces_are_right_for_the_occasion_and_weather():
    for occasion, weather in itertools.product(OCCASIONS, WEATHERS):
        rec = recommend(make(occasion=occasion, weather=weather))
        for outfit in rec.outfits:
            for item in piece_items(outfit):
                assert occasion in item.occasions, (item.id, occasion)
                if weather == "hot":
                    assert item.warmth < 3, (item.id, weather)


def test_cold_outfits_have_a_warm_layer_when_one_exists():
    for occasion in ("casual", "work", "party"):
        rec = recommend(make(occasion=occasion, weather="cold"))
        for outfit in rec.outfits:
            assert any(i.warmth >= 2 for i in core_items(outfit)), outfit.summary


def test_no_shorts_or_sandals_in_the_cold():
    rec = recommend(make(occasion="casual", weather="cold"))
    for outfit in rec.outfits:
        for item in piece_items(outfit):
            assert not (item.warmth == 0 and item.slot in ("bottom", "footwear"))


def test_pieces_can_be_worn_together():
    for occasion, weather, focus in itertools.product(OCCASIONS, WEATHERS, FOCUSES):
        for outfit in recommend(make(occasion=occasion, weather=weather, focus=focus)).outfits:
            items = piece_items(outfit)
            groups = {i.audience for i in items if i.audience != "any"}
            assert len(groups) <= 1, outfit.summary
            core = core_items(outfit)
            spread = max(i.formality for i in core) - min(i.formality for i in core)
            assert spread <= 2, outfit.summary
            ethnic_extra = [i for i in items if i.category == "ethnic_wear" and i.slot in ("outer", "accessory")]
            if ethnic_extra:
                assert any(i.category == "ethnic_wear" for i in core), outfit.summary
            for i in core:
                if i.slot == "bottom" and i.category == "ethnic_wear":
                    tops = [t for t in core if t.slot == "top"]
                    assert all(t.category == "ethnic_wear" for t in tops), outfit.summary


# ---------------- the person chooses what to see ----------------


def test_womenswear_and_menswear_focus_filters():
    for occasion in OCCASIONS:
        women = recommend(make(occasion=occasion, focus="womenswear"))
        men = recommend(make(occasion=occasion, focus="menswear"))
        for outfit in women.outfits:
            assert all(i.audience != "masculine" for i in piece_items(outfit))
        for outfit in men.outfits:
            assert all(i.audience != "feminine" for i in piece_items(outfit))
        for group in (*women.styles, *men.styles):
            for item in group.items:
                assert item.item_id in BY_ID


def test_focus_all_can_show_both():
    rec = recommend(make(occasion="wedding", focus="all"))
    assert rec.outfits


# ---------------- preferences matter most ----------------


def test_style_preference_steers_the_results():
    streetwear = recommend(make(occasion="casual", styles=("streetwear",)))
    formal = recommend(make(occasion="casual", styles=("formal",)))

    def share(rec, style):
        items = [i for o in rec.outfits for i in core_items(o)]
        return sum(1 for i in items if style in i.styles) / len(items)

    assert share(streetwear, "streetwear") > share(formal, "streetwear")
    assert share(streetwear, "streetwear") >= 0.6


def test_category_preference_steers_the_style_groups():
    rec = recommend(make(occasion="casual", categories=("jeans", "t_shirts")))
    assert [g.category for g in rec.styles] == ["t_shirts", "jeans"] or [g.category for g in rec.styles] == ["jeans", "t_shirts"]


def test_ethnic_preference_for_a_wedding_gives_ethnic_wear():
    rec = recommend(make(occasion="wedding", styles=("ethnic",), categories=("ethnic_wear",)))
    ethnic = sum(1 for o in rec.outfits if any(i.category == "ethnic_wear" for i in core_items(o)))
    assert ethnic >= 4


def test_a_small_budget_lowers_the_price_level():
    def mean_tier(rec):
        items = [i for o in rec.outfits for i in core_items(o)]
        return sum(i.tier for i in items) / len(items)

    small = recommend(make(occasion="work", budget_max=700))
    large = recommend(make(occasion="work", budget_max=50000))
    assert mean_tier(small) < mean_tier(large)


def test_budget_in_other_currencies_is_converted():
    cheap_usd = recommend(make(occasion="work", budget_max=10, currency="USD"))  # about 830 INR
    cheap_inr = recommend(make(occasion="work", budget_max=830, currency="INR"))
    assert [o.summary for o in cheap_usd.outfits] == [o.summary for o in cheap_inr.outfits]
    assert any("converted" in n for n in cheap_usd.notes)


# ---------------- body shape and weight ----------------


def test_body_shape_never_removes_choices():
    ids = None
    for shape in SHAPES:
        scored = score_all(make(occasion="party", body=body(shape)), shape, None)
        current = {s.item.id for s in scored}
        assert ids is None or current == ids
        ids = current
    for shape in SHAPES:
        rec = recommend(make(occasion="party", body=body(shape)))
        assert len(rec.outfits) >= 3


def test_body_shape_only_nudges_scores_a_little():
    base = {s.item.id: s.score for s in score_all(make(occasion="party"), None, None)}
    for shape in SHAPES:
        for s in score_all(make(occasion="party"), shape, None):
            diff = s.score - base[s.item.id]
            assert 0 <= diff <= MAX_BOOST + 1e-9, (shape, s.item.id, diff)


def test_height_only_nudges_scores_a_little():
    base = {s.item.id: s.score for s in score_all(make(occasion="party"), None, None)}
    for band in ("short", "tall"):
        for s in score_all(make(occasion="party"), None, band):
            assert 0 <= s.score - base[s.item.id] <= MAX_BOOST + 1e-9


def test_there_is_no_weight_or_bmi_input():
    assert not hasattr(FashionInputs, "weight_kg")
    assert not hasattr(BodyInfo, "weight_kg")
    fields = set(FashionInputs.__dataclass_fields__) | set(BodyInfo.__dataclass_fields__)
    assert not any("weight" in f or "bmi" in f for f in fields)


def test_nothing_in_the_output_mentions_bmi_or_weight():
    for undertone in UNDERTONES:
        rec = recommend(
            make(occasion="work", undertone=undertone, skin_hex="#A0693F", body=body("pear"), height_cm=150, budget_max=2000)
        )
        texts = list(rec.tips) + list(rec.notes)
        for o in rec.outfits:
            texts += list(o.reasons) + [o.summary]
        for g in rec.styles:
            texts += [i.reason for i in g.items]
        texts += [c.reason for c in (*rec.palette.best, *rec.palette.neutrals, *rec.palette.sparingly)]
        for t in texts:
            assert "bmi" not in t.lower()
    # the only mention is the promise that weight is never used
    assert any("weight is never used" in n for n in rec.notes)


def test_shape_tips_are_optional_and_positive():
    for shape in SHAPES:
        rec = recommend(make(body=body(shape)))
        shape_tips = [t for t in rec.tips if t.startswith("Optional")]
        assert len(shape_tips) == 1
        text = shape_tips[0].lower()
        for bad in ("hide", "slim", "flaw", "problem", "avoid", "too "):
            assert bad not in text, (shape, text)


def test_body_shape_inference():
    assert infer_body_shape(90, 78, 104) == "pear"
    assert infer_body_shape(104, 80, 90) == "inverted_triangle"
    assert infer_body_shape(96, 70, 98) == "hourglass"
    assert infer_body_shape(96, 80, 98) == "rectangle"
    assert infer_body_shape(96, 96, 98) == "apple"
    assert infer_body_shape(0, 0, 0) == "rectangle"


def test_a_named_avatar_shape_wins_over_inference():
    assert effective_shape(body("hourglass", chest=100, waist=100, hip=100)) == "hourglass"
    assert effective_shape(body("custom", chest=90, waist=78, hip=104)) == "pear"
    assert effective_shape(None) is None


def test_height_bands():
    assert height_band(150) == "short"
    assert height_band(172) == "average"
    assert height_band(185) == "tall"
    assert height_band(None) is None


# ---------------- colours ----------------


def test_warm_and_cool_undertones_get_different_palettes():
    warm, _, _ = build_palette("warm", "#C68642")
    cool, _, _ = build_palette("cool", "#C68642")
    warm_names = {c.name for c in warm.best}
    cool_names = {c.name for c in cool.best}
    assert warm_names != cool_names
    assert {"Mustard", "Rust", "Terracotta", "Olive", "Orange", "Coral"} & warm_names
    assert not {"Mustard", "Orange"} & cool_names
    assert {"Royal blue", "Emerald", "Purple", "Plum", "Burgundy", "Magenta"} & cool_names
    assert not {"Lavender", "Rose pink"} & warm_names


def test_sparingly_colours_are_the_opposite_undertone():
    warm, _, _ = build_palette("warm", "#C68642")
    cool, _, _ = build_palette("cool", "#C68642")
    assert {c.name for c in warm.sparingly} <= {"Lavender", "Rose pink", "Sky blue", "Mint", "Purple", "Magenta"}
    assert {c.name for c in cool.sparingly} <= {"Mustard", "Orange", "Rust", "Terracotta", "Yellow", "Khaki", "Coral", "Olive", "Peach"}


def test_unknown_undertone_gives_a_general_palette_without_warnings():
    palette, non_neutral, neutrals = build_palette(None, None)
    assert palette.best and palette.neutrals
    assert palette.sparingly == ()
    assert all(c.family != "neutral" for c in non_neutral)
    assert all(c.family == "neutral" for c in neutrals)
    assert len({c.name for c in palette.best}) == len(palette.best)


def test_depth_changes_the_palette():
    deep, _, _ = build_palette("warm", "#4B2E1E")
    light, _, _ = build_palette("warm", "#F1D3BC")
    assert [c.name for c in deep.best] != [c.name for c in light.best]


def test_bad_skin_colour_is_ignored():
    rec = recommend(make(undertone="warm", skin_hex="not-a-colour"))
    assert rec.used.skin_tone_hex is None
    assert any("avatar" in n.lower() for n in rec.notes)


def test_outfit_colours_come_from_the_palette_rules():
    for undertone in UNDERTONES:
        for occasion in OCCASIONS:
            rec = recommend(make(occasion=occasion, undertone=undertone, skin_hex="#C68642"))
            for outfit in rec.outfits:
                for p in outfit.pieces:
                    colour = BY_NAME[p.colour_name]
                    assert p.colour_hex == colour.hex
                    assert occasion in colour.occasions, (occasion, p.colour_name, p.name)
                top = next((p for p in outfit.pieces if p.slot in ("top", "onepiece")), None)
                bottom = next((p for p in outfit.pieces if p.slot == "bottom"), None)
                if top and bottom:
                    assert top.colour_name != bottom.colour_name, outfit.summary


def test_metal_follows_undertone():
    assert metal_for("cool").name == "Silver"
    assert metal_for("warm").name == "Gold"
    assert metal_for(None).name == "Gold"
    rec = recommend(make(occasion="party", undertone="cool", focus="all"))
    colours = [p.colour_name for o in rec.outfits for p in o.pieces if BY_ID[p.item_id].metal]
    assert colours and set(colours) == {"Silver"}
    rec = recommend(make(occasion="party", undertone="warm"))
    colours = [p.colour_name for o in rec.outfits for p in o.pieces if BY_ID[p.item_id].metal]
    assert not colours or set(colours) == {"Gold"}


def test_no_black_or_plain_white_at_weddings():
    for undertone in UNDERTONES:
        rec = recommend(make(occasion="wedding", undertone=undertone))
        for outfit in rec.outfits:
            assert not {"Black", "White"} & {p.colour_name for p in outfit.pieces}, outfit.summary


def test_outfits_use_a_variety_of_colours():
    rec = recommend(make(occasion="party", undertone="warm", skin_hex="#C68642"))
    statement = {next(p.colour_name for p in o.pieces if p.slot in ("top", "onepiece")) for o in rec.outfits}
    assert len(statement) >= 3


def test_outfits_are_different_from_each_other():
    for occasion in OCCASIONS:
        rec = recommend(make(occasion=occasion))
        assert len({o.summary for o in rec.outfits}) == len(rec.outfits)
        primaries = [o.pieces[0].item_id for o in rec.outfits]
        assert len(set(primaries)) >= min(3, len(primaries))


# ---------------- output details ----------------


def test_results_are_the_same_every_time():
    inp = make(occasion="party", weather="hot", undertone="warm", skin_hex="#A0693F", styles=("party", "ethnic"),
               categories=("ethnic_wear", "dresses"), budget_min=500, budget_max=4000, body=body("pear"), height_cm=165)
    a = recommend(inp)
    b = recommend(inp)
    assert a == b


def test_used_inputs_are_reported():
    rec = recommend(make(occasion="work", weather="cold", focus="menswear", undertone="cool", skin_hex="#C68642",
                         body=body("custom", chest=90, waist=78, hip=104), height_cm=185, styles=("formal",),
                         categories=("shirts",), budget_min=500, budget_max=3000))
    u = rec.used
    assert (u.occasion, u.weather, u.focus, u.undertone) == ("work", "cold", "menswear", "cool")
    assert u.body_shape == "pear" and u.height_band == "tall"
    assert u.styles == ("formal",) and u.categories == ("shirts",)
    assert (u.budget_min, u.budget_max, u.currency) == (500, 3000, "INR")
    assert rec.rules_version == RULES_VERSION


def test_notes_explain_missing_information():
    rec = recommend(make())
    text = " ".join(rec.notes).lower()
    assert "undertone" in text and "avatar" in text
    rec = recommend(make(undertone="warm", skin_hex="#C68642"))
    text = " ".join(rec.notes).lower()
    assert "undertone has not" not in text and "create an avatar" not in text


def test_tips_match_the_situation():
    warm = recommend(make(undertone="warm")).tips
    cool = recommend(make(undertone="cool")).tips
    assert any("Gold" in t for t in warm) and any("Silver" in t for t in cool)
    assert any("black and plain white" in t for t in recommend(make(occasion="wedding")).tips)
    assert any("cotton and linen" in t for t in recommend(make(weather="hot")).tips)
    assert any("longer layers" in t.lower() for t in recommend(make(height_cm=190)).tips)
    assert recommend(make()).tips[-1].startswith("These are ideas")


def test_style_groups_are_ordered_and_limited():
    rec = recommend(make(occasion="casual"))
    assert all(1 <= len(g.items) <= 3 for g in rec.styles)
    assert len({g.category for g in rec.styles}) == len(rec.styles)
    assert all(i.reason for g in rec.styles for i in g.items)


def test_summaries_do_not_repeat_the_colour_word():
    for occasion, weather in itertools.product(OCCASIONS, WEATHERS):
        for outfit in recommend(make(occasion=occasion, weather=weather)).outfits:
            for part in outfit.summary.split(", "):
                words = part.lower().split()
                assert len(words) == len(set(words)) or words[0] != words[1], part


def test_belts_and_pocket_squares_never_go_with_ethnic_wear():
    for occasion, weather, focus in itertools.product(OCCASIONS, WEATHERS, FOCUSES):
        rec = recommend(make(occasion=occasion, weather=weather, focus=focus, styles=("ethnic",), categories=("ethnic_wear",)))
        for outfit in rec.outfits:
            items = piece_items(outfit)
            if any(i.category == "ethnic_wear" for i in items if i.slot in ("top", "bottom", "onepiece")):
                assert not any(i.western_only for i in items), outfit.summary


def test_the_same_jacket_is_not_in_every_outfit():
    for occasion, weather in itertools.product(OCCASIONS, ("mild", "cold")):
        rec = recommend(make(occasion=occasion, weather=weather))
        outers = [i.id for o in rec.outfits for i in piece_items(o) if i.slot == "outer"]
        for outer in set(outers):
            assert outers.count(outer) <= 2, (occasion, weather, outer)
'@

W "documentation\ADR-0006-fashion-rules.md" @'
# ADR-0006: Rule-based fashion recommendations

Status: accepted (Sprint 6)

Approach: a transparent rules engine, not an AI model. It lives in backend/app/engines/fashion
as plain data and small functions: colours.py (palette and undertone rules), catalog.py (garments
and their attributes), scoring.py, outfits.py, tips.py. It uses no database and no web framework,
so it can be tested on its own. Every suggestion carries a plain-language reason.

Inputs: occasion, weather (chosen by the person: hot, mild or cold), a "show me" focus
(everything, womenswear or menswear, chosen by the person and never guessed from gender), saved
style and category preferences, budget, skin undertone (from a 3-question quiz; only the result is
saved), skin tone and body proportions from the active avatar, and height.

Rules of the road:
- Preferences count most. Nothing is excluded because of body shape.
- Body shape and height only add small positive nudges (at most 0.08) and optional tips.
- Weight and BMI are not inputs and are never used. The API refuses requests that contain them.
- Results are deterministic: the same inputs always give the same outputs.
- Colour and style guidance is a starting point drawn from common styling guidance, kept as data
  so the owner can review and change it. rules_version is returned with every response.
- Prices are rough levels (tier 1 to 4), replaced by real products in Sprint 9.

Not included: real products, showing outfits on the avatar (Sprint 8), live weather.
'@

W "frontend\app\(app)\dashboard\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import { getMe } from "@/lib/api/account";
import { type AvatarRecord, activateAvatar, deleteAvatar, listAvatars } from "@/lib/api/avatars";
import { errorMessage } from "@/lib/api/errors";
import { summarizeAvatar } from "@/lib/avatar/summary";
import { useRequireSession } from "@/lib/auth/useSession";

const MAX_AVATARS = 10;

export default function DashboardPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const token = session?.access_token;
  const [name, setName] = useState<string | null>(null);
  const [avatars, setAvatars] = useState<AvatarRecord[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const refresh = useCallback(async () => {
    if (!token) return;
    try {
      const [me, list] = await Promise.all([getMe(token), listAvatars(token)]);
      if (!me.profile) {
        router.replace("/onboarding");
        return;
      }
      setName(me.profile.name);
      setAvatars(list);
      setError(null);
    } catch (e) {
      setError(errorMessage(e));
    }
  }, [token, router]);

  useEffect(() => {
    void refresh();
  }, [refresh]);

  async function makeActive(avatar: AvatarRecord) {
    if (!token) return;
    setBusyId(avatar.id);
    try {
      await activateAvatar(token, avatar.id);
      await refresh();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusyId(null);
    }
  }

  async function remove(avatar: AvatarRecord) {
    if (!token) return;
    if (!window.confirm(`Delete "${avatar.name}"? This cannot be undone.`)) return;
    setBusyId(avatar.id);
    try {
      await deleteAvatar(token, avatar.id);
      await refresh();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusyId(null);
    }
  }

  if (sessionError) {
    return (
      <Shell title="Your digital twin">
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session || (avatars === null && !error)) {
    return (
      <Shell title="Your digital twin">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  const count = avatars?.length ?? 0;

  return (
    <Shell title={name ? `Hi ${name}, this is your digital twin` : "Your digital twin"} wide>
      {error && <div className={errorClass}>{error}</div>}

      <div className="mb-5 flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-white/60">
          {count} of {MAX_AVATARS} avatars
        </p>
        {count < MAX_AVATARS ? (
          <Link href="/studio?new=1" className="rounded-md bg-white px-4 py-2 text-sm font-medium text-black">
            Create new avatar
          </Link>
        ) : (
          <span className="text-xs text-white/50">Delete an avatar to make room for a new one.</span>
        )}
      </div>

      {count === 0 && !error && (
        <div className="rounded-md border border-white/10 p-6 text-center text-sm text-white/70">
          You have no saved avatar yet. Create your first digital twin in the studio.
        </div>
      )}

      <ul className="grid gap-3 sm:grid-cols-2">
        {(avatars ?? []).map((a) => (
          <li key={a.id} className="rounded-lg border border-white/10 bg-white/5 p-4">
            <div className="flex items-start justify-between gap-2">
              <h2 className="font-medium">{a.name}</h2>
              {a.is_active && (
                <span className="rounded-full bg-emerald-500/20 px-2 py-0.5 text-xs text-emerald-300">Active</span>
              )}
            </div>
            <p className="mt-1 text-sm text-white/60">{summarizeAvatar(a.params)}</p>
            <p className="mt-1 text-xs text-white/40">
              Updated {new Date(a.updated_at).toLocaleDateString()}
            </p>
            <div className="mt-3 flex flex-wrap gap-2">
              <Link href={`/studio?avatar=${a.id}`} className="rounded-md bg-white px-3 py-1.5 text-xs font-medium text-black">
                Edit
              </Link>
              {!a.is_active && (
                <button
                  className="rounded-md border border-white/20 px-3 py-1.5 text-xs disabled:opacity-50"
                  disabled={busyId === a.id}
                  onClick={() => makeActive(a)}
                >
                  Make active
                </button>
              )}
              <button
                className="rounded-md border border-red-400/40 px-3 py-1.5 text-xs text-red-300 disabled:opacity-50"
                disabled={busyId === a.id}
                onClick={() => remove(a)}
              >
                Delete
              </button>
            </div>
          </li>
        ))}
      </ul>

      <div className="mt-8 grid gap-3 sm:grid-cols-3">
        <Link href="/fashion" className={`${secondaryButtonClass} block text-center`}>Fashion ideas</Link>
        <Link href="/profile" className={`${secondaryButtonClass} block text-center`}>Profile and measurements</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}
'@

W "frontend\app\(app)\fashion\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import FashionResults from "@/components/fashion/FashionResults";
import UndertoneQuiz from "@/components/fashion/UndertoneQuiz";
import { getMe } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import {
  type Focus,
  type Occasion,
  type Recommendation,
  type Undertone,
  type Weather,
  getRecommendations,
  getSkinProfile,
  saveSkinProfile,
} from "@/lib/api/fashion";
import { useRequireSession } from "@/lib/auth/useSession";
import {
  FOCUS_OPTIONS,
  OCCASION_OPTIONS,
  UNDERTONE_LABELS,
  WEATHER_OPTIONS,
} from "@/lib/fashion/options";

function Choice<T extends string>(props: {
  label: string;
  options: { value: T; label: string }[];
  value: T;
  onChange: (v: T) => void;
}) {
  return (
    <div>
      <div className="mb-1 text-xs text-white/50">{props.label}</div>
      <div className="flex flex-wrap gap-1.5">
        {props.options.map((o) => (
          <button
            key={o.value}
            type="button"
            aria-pressed={props.value === o.value}
            onClick={() => props.onChange(o.value)}
            className={`rounded-md border px-3 py-1.5 text-xs ${
              props.value === o.value ? "border-white bg-white text-black" : "border-white/20"
            }`}
          >
            {o.label}
          </button>
        ))}
      </div>
    </div>
  );
}

export default function FashionPage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const token = session?.access_token;

  const [undertone, setUndertone] = useState<Undertone | null | undefined>(undefined);
  const [showQuiz, setShowQuiz] = useState(false);
  const [occasion, setOccasion] = useState<Occasion>("casual");
  const [weather, setWeather] = useState<Weather>("mild");
  const [focus, setFocus] = useState<Focus>("all");
  const [result, setResult] = useState<Recommendation | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!token) return;
    let cancelled = false;
    Promise.all([getMe(token), getSkinProfile(token)])
      .then(([me, skin]) => {
        if (cancelled) return;
        if (!me.profile) {
          router.replace("/onboarding");
          return;
        }
        setUndertone(skin.undertone);
      })
      .catch((e) => {
        if (!cancelled) setError(errorMessage(e));
      });
    return () => {
      cancelled = true;
    };
  }, [token, router]);

  useEffect(() => {
    if (!token || undertone === undefined) return;
    let cancelled = false;
    setBusy(true);
    getRecommendations(token, { occasion, weather, focus })
      .then((r) => {
        if (cancelled) return;
        setResult(r);
        setError(null);
      })
      .catch((e) => {
        if (!cancelled) setError(errorMessage(e));
      })
      .finally(() => {
        if (!cancelled) setBusy(false);
      });
    return () => {
      cancelled = true;
    };
  }, [token, undertone, occasion, weather, focus]);

  async function chooseUndertone(value: Undertone | null) {
    if (!token) return;
    await saveSkinProfile(token, value);
    setUndertone(value);
    setShowQuiz(false);
  }

  if (sessionError) {
    return (
      <Shell title="Fashion ideas" wide>
        <div className={errorClass}>{sessionError}</div>
      </Shell>
    );
  }
  if (loading || !session || (undertone === undefined && !error)) {
    return (
      <Shell title="Fashion ideas" wide>
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  return (
    <Shell title="Fashion ideas for you" wide>
      {error && <div className={errorClass}>{error}</div>}

      <div className="mb-6 space-y-4">
        <Choice label="Occasion" options={OCCASION_OPTIONS} value={occasion} onChange={setOccasion} />
        <Choice label="Weather" options={WEATHER_OPTIONS} value={weather} onChange={setWeather} />
        <Choice label="Show me" options={FOCUS_OPTIONS} value={focus} onChange={setFocus} />
      </div>

      <div className="mb-6">
        {showQuiz || undertone === null ? (
          <UndertoneQuiz
            onResult={chooseUndertone}
            onCancel={undertone === null ? undefined : () => setShowQuiz(false)}
          />
        ) : (
          <p className="text-sm text-white/70">
            Your undertone: <b>{undertone ? UNDERTONE_LABELS[undertone] : "Not set"}</b>{" "}
            <button className="ml-2 underline" onClick={() => setShowQuiz(true)}>
              Change
            </button>
          </p>
        )}
      </div>

      {busy && !result && <p className="text-sm text-white/60">Finding ideas...</p>}
      {result && (
        <div className={busy ? "opacity-60 transition-opacity" : ""}>
          <FashionResults result={result} />
        </div>
      )}

      <p className="mt-8 text-xs text-white/40">
        These are suggestions, not rules. Change your styles, categories and budget in your{" "}
        <Link href="/profile" className="underline">profile</Link>.
      </p>
      <div className="mt-4 grid gap-3 sm:grid-cols-2">
        <Link href="/dashboard" className={`${secondaryButtonClass} block text-center`}>My digital twin</Link>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
      </div>
    </Shell>
  );
}
'@

W "frontend\app\(app)\profile\page.tsx" @'
"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { type ReactNode, useCallback, useEffect, useState } from "react";
import MeasurementsForm from "@/components/auth/MeasurementsForm";
import PreferencesForm from "@/components/auth/PreferencesForm";
import ProfileForm from "@/components/auth/ProfileForm";
import Shell from "@/components/auth/Shell";
import { errorClass, secondaryButtonClass } from "@/components/auth/styles";
import {
  type Me,
  getMe,
  recordConsent,
  saveMeasurements,
  savePreferences,
  saveProfile,
} from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { useRequireSession } from "@/lib/auth/useSession";
import { GENDER_OPTIONS } from "@/lib/auth/validation";
import { BMI_NOTE } from "@/lib/health/measurements";
import { CATEGORY_OPTIONS, STYLE_OPTIONS, labelFor } from "@/lib/preferences/options";

type Section = "basics" | "measurements" | "preferences";

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="flex justify-between gap-4">
      <dt className="text-white/60">{label}</dt>
      <dd className="text-right">{children}</dd>
    </div>
  );
}

export default function ProfilePage() {
  const router = useRouter();
  const { session, loading, error: sessionError } = useRequireSession();
  const [me, setMe] = useState<Me | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [editing, setEditing] = useState<Section | null>(null);
  const token = session?.access_token;

  const load = useCallback(async () => {
    if (!token) return;
    try {
      const data = await getMe(token);
      if (!data.profile) {
        router.replace("/onboarding");
        return;
      }
      setMe(data);
    } catch (e) {
      setLoadError(errorMessage(e));
    }
  }, [token, router]);

  useEffect(() => {
    void load();
  }, [load]);

  if (sessionError || loadError) {
    return (
      <Shell title="Your profile">
        <div className={errorClass}>{sessionError ?? loadError}</div>
      </Shell>
    );
  }
  if (loading || !me || !me.profile || !token) {
    return (
      <Shell title="Your profile">
        <p className="text-sm text-white/60">Loading...</p>
      </Shell>
    );
  }

  const profile = me.profile;
  const m = me.measurements;
  const prefs = me.preferences;
  const genderLabel = GENDER_OPTIONS.find((o) => o.value === profile.gender)?.label ?? "Not specified";
  const done = async () => {
    setEditing(null);
    await load();
  };

  if (editing === "basics") {
    return (
      <Shell title="Edit profile">
        <ProfileForm
          initial={profile}
          needsConsent={!me.data_processing_consent}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value, consentGiven) => {
            if (!me.data_processing_consent && consentGiven) await recordConsent(token, true);
            await saveProfile(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  if (editing === "measurements") {
    return (
      <Shell title="Edit measurements">
        <MeasurementsForm
          initial={m}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value) => {
            await saveMeasurements(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  if (editing === "preferences") {
    return (
      <Shell title="Edit style preferences">
        <PreferencesForm
          initial={prefs}
          submitLabel="Save changes"
          onCancel={() => setEditing(null)}
          onSubmit={async (value) => {
            await savePreferences(token, value);
            await done();
          }}
        />
      </Shell>
    );
  }

  const hasMeasurements = m.height_cm !== null && m.weight_kg !== null;
  const budget =
    prefs && (prefs.budget_min !== null || prefs.budget_max !== null)
      ? `${prefs.currency} ${prefs.budget_min ?? 0} - ${prefs.budget_max ?? "any"}`
      : "Not set";

  return (
    <Shell title="Your profile">
      <section>
        <dl className="space-y-3 text-sm">
          <Row label="Name">{profile.name}</Row>
          <Row label="Email">{me.email ?? "-"}</Row>
          <Row label="Age">{profile.age}</Row>
          <Row label="Gender">{genderLabel}</Row>
          <Row label="Country">{profile.country}</Row>
        </dl>
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("basics")}>Edit profile</button>
      </section>

      <section className="mt-6 border-t border-white/10 pt-6">
        <h2 className="mb-3 text-sm font-semibold">Measurements</h2>
        {hasMeasurements ? (
          <>
            <dl className="space-y-3 text-sm">
              <Row label="Height">{m.height_cm} cm</Row>
              <Row label="Weight">{m.weight_kg} kg</Row>
              <Row label="BMI">{m.bmi?.toFixed(1) ?? "-"}</Row>
            </dl>
            <p className="mt-2 text-xs text-white/50">{BMI_NOTE}</p>
          </>
        ) : (
          <p className="text-sm text-white/60">Not added yet.</p>
        )}
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("measurements")}>
          {hasMeasurements ? "Edit measurements" : "Add measurements"}
        </button>
      </section>

      <section className="mt-6 border-t border-white/10 pt-6">
        <h2 className="mb-3 text-sm font-semibold">Style preferences</h2>
        {prefs ? (
          <dl className="space-y-3 text-sm">
            <Row label="Styles">
              {prefs.clothing_styles.length ? prefs.clothing_styles.map((v) => labelFor(STYLE_OPTIONS, v)).join(", ") : "Not set"}
            </Row>
            <Row label="Shops for">
              {prefs.categories.length ? prefs.categories.map((v) => labelFor(CATEGORY_OPTIONS, v)).join(", ") : "Not set"}
            </Row>
            <Row label="Budget">{budget}</Row>
          </dl>
        ) : (
          <p className="text-sm text-white/60">Not added yet.</p>
        )}
        <button className={`${secondaryButtonClass} mt-4`} onClick={() => setEditing("preferences")}>
          {prefs ? "Edit preferences" : "Add preferences"}
        </button>
      </section>

      <div className="mt-8 space-y-3">
        <Link href="/dashboard" className={`${secondaryButtonClass} block text-center`}>My digital twin</Link>
        <Link href="/fashion" className={`${secondaryButtonClass} block text-center`}>Fashion ideas</Link>
        <Link href="/studio" className={`${secondaryButtonClass} block text-center`}>Open the studio</Link>
        <Link href="/settings" className={`${secondaryButtonClass} block text-center`}>Settings</Link>
      </div>
    </Shell>
  );
}
'@

W "frontend\components\fashion\FashionResults.tsx" @'
"use client";

import type { PaletteColour, Recommendation } from "@/lib/api/fashion";
import { UNDERTONE_LABELS } from "@/lib/fashion/options";
import { CATEGORY_OPTIONS, STYLE_OPTIONS, labelFor } from "@/lib/preferences/options";

function Swatches({ title, colours }: { title: string; colours: PaletteColour[] }) {
  if (colours.length === 0) return null;
  return (
    <div className="mb-4">
      <h3 className="mb-2 text-xs uppercase tracking-wide text-white/50">{title}</h3>
      <ul className="flex flex-wrap gap-3">
        {colours.map((c) => (
          <li key={c.name} className="w-24 text-center">
            <div
              role="img"
              aria-label={`${c.name}: ${c.reason}`}
              title={c.reason}
              style={{ background: c.hex }}
              className="mx-auto h-10 w-10 rounded-full border border-white/25"
            />
            <div className="mt-1 text-xs">{c.name}</div>
          </li>
        ))}
      </ul>
    </div>
  );
}

export default function FashionResults({ result }: { result: Recommendation }) {
  const u = result.used;
  const chips: string[] = [];
  if (u.undertone && u.undertone in UNDERTONE_LABELS) {
    chips.push(`${UNDERTONE_LABELS[u.undertone as keyof typeof UNDERTONE_LABELS]} undertone`);
  }
  if (u.skin_tone_hex) chips.push("Your avatar's skin tone");
  for (const s of u.styles) chips.push(labelFor(STYLE_OPTIONS, s));
  for (const c of u.categories) chips.push(labelFor(CATEGORY_OPTIONS, c));
  if (u.budget_max !== null) chips.push(`Budget up to ${u.currency} ${u.budget_max}`);

  return (
    <div className="space-y-8">
      {chips.length > 0 && (
        <div>
          <p className="mb-2 text-xs text-white/50">Based on</p>
          <ul className="flex flex-wrap gap-2">
            {chips.map((c) => (
              <li key={c} className="rounded-full border border-white/15 px-3 py-1 text-xs text-white/80">{c}</li>
            ))}
          </ul>
        </div>
      )}

      {result.notes.length > 0 && (
        <ul className="space-y-1 rounded-md bg-white/5 p-3 text-xs text-white/70">
          {result.notes.map((n) => (
            <li key={n}>{n}</li>
          ))}
        </ul>
      )}

      <section>
        <h2 className="mb-3 text-lg font-medium">Your colours</h2>
        <Swatches title="Best for you" colours={result.palette.best} />
        <Swatches title="Neutrals that work" colours={result.palette.neutrals} />
        <Swatches title="Wear with care" colours={result.palette.sparingly} />
        <p className="text-xs text-white/40">Hover over or tap a colour to see why it was chosen.</p>
      </section>

      <section>
        <h2 className="mb-3 text-lg font-medium">Outfit ideas</h2>
        <ul className="grid gap-3 sm:grid-cols-2">
          {result.outfits.map((o) => (
            <li key={o.name + o.summary} className="rounded-lg border border-white/10 bg-white/5 p-4">
              <div className="flex items-start justify-between gap-2">
                <h3 className="font-medium">{o.name}</h3>
                <span className="rounded-full border border-white/15 px-2 py-0.5 text-xs text-white/60 capitalize">{o.audience}</span>
              </div>
              <ul className="mt-3 space-y-1.5">
                {o.pieces.map((p) => (
                  <li key={p.item_id} className="flex items-center gap-2 text-sm">
                    <span
                      aria-hidden="true"
                      style={{ background: p.colour_hex }}
                      className="inline-block h-4 w-4 shrink-0 rounded-full border border-white/25"
                    />
                    <span>
                      {p.colour_name} {p.name.toLowerCase()}
                    </span>
                  </li>
                ))}
              </ul>
              <ul className="mt-3 list-disc space-y-1 pl-4 text-xs text-white/60">
                {o.reasons.map((r) => (
                  <li key={r}>{r}</li>
                ))}
              </ul>
            </li>
          ))}
        </ul>
      </section>

      {result.styles.length > 0 && (
        <section>
          <h2 className="mb-3 text-lg font-medium">Styles to look for</h2>
          <div className="grid gap-3 sm:grid-cols-2">
            {result.styles.map((g) => (
              <div key={g.category} className="rounded-lg border border-white/10 p-4">
                <h3 className="mb-2 text-sm font-medium">{g.label}</h3>
                <ul className="space-y-1 text-sm">
                  {g.items.map((i) => (
                    <li key={i.item_id}>
                      {i.name}
                      <span className="block text-xs text-white/50">{i.reason}</span>
                    </li>
                  ))}
                </ul>
              </div>
            ))}
          </div>
        </section>
      )}

      <section>
        <h2 className="mb-3 text-lg font-medium">Styling tips</h2>
        <ul className="list-disc space-y-2 pl-5 text-sm text-white/80">
          {result.tips.map((t) => (
            <li key={t}>{t}</li>
          ))}
        </ul>
      </section>
    </div>
  );
}
'@

W "frontend\components\fashion\UndertoneQuiz.tsx" @'
"use client";

import { useState } from "react";
import type { Undertone } from "@/lib/api/fashion";
import { errorMessage } from "@/lib/api/errors";
import { QUIZ, computeUndertone } from "@/lib/fashion/undertone";
import { UNDERTONE_LABELS } from "@/lib/fashion/options";

interface Props {
  onResult: (undertone: Undertone) => Promise<void>;
  onCancel?: () => void;
}

export default function UndertoneQuiz({ onResult, onCancel }: Props) {
  const [answers, setAnswers] = useState<(Undertone | null)[]>(QUIZ.map(() => null));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const result = computeUndertone(answers);

  async function save(value: Undertone) {
    setBusy(true);
    setError(null);
    try {
      await onResult(value);
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="rounded-lg border border-white/10 bg-white/5 p-4">
      <h2 className="font-medium">Find your skin undertone</h2>
      <p className="mt-1 text-xs text-white/60">
        A quick guide, not a measurement. We only save the result (cool, warm or neutral), not your
        answers, and you can change it any time.
      </p>

      <div className="mt-4 space-y-4">
        {QUIZ.map((q, qi) => (
          <div key={q.id}>
            <p className="mb-2 text-sm">{q.text}</p>
            <div className="flex flex-wrap gap-2">
              {q.options.map((o) => (
                <button
                  key={o.label}
                  type="button"
                  aria-pressed={answers[qi] === o.value}
                  onClick={() => setAnswers(answers.map((a, i) => (i === qi ? o.value : a)))}
                  className={`rounded-md border px-3 py-1.5 text-xs ${
                    answers[qi] === o.value ? "border-white bg-white text-black" : "border-white/20"
                  }`}
                >
                  {o.label}
                </button>
              ))}
            </div>
          </div>
        ))}
      </div>

      {result && (
        <p className="mt-4 text-sm">
          Your result: <b>{UNDERTONE_LABELS[result]}</b>
        </p>
      )}
      {error && <p className="mt-2 text-xs text-red-300">{error}</p>}

      <div className="mt-4 flex flex-wrap gap-2">
        <button
          type="button"
          disabled={!result || busy}
          onClick={() => result && save(result)}
          className="rounded-md bg-white px-4 py-2 text-sm font-medium text-black disabled:opacity-40"
        >
          {busy ? "Saving..." : "Save my undertone"}
        </button>
        {onCancel && (
          <button type="button" disabled={busy} onClick={onCancel} className="rounded-md border border-white/20 px-4 py-2 text-sm">
            Cancel
          </button>
        )}
      </div>

      <div className="mt-4 border-t border-white/10 pt-3 text-xs text-white/60">
        Already know yours?{" "}
        {(["cool", "warm", "neutral"] as Undertone[]).map((u) => (
          <button
            key={u}
            type="button"
            disabled={busy}
            onClick={() => save(u)}
            className="mr-2 rounded border border-white/20 px-2 py-1 text-white/80 disabled:opacity-40"
          >
            {UNDERTONE_LABELS[u]}
          </button>
        ))}
      </div>
    </section>
  );
}
'@

W "frontend\lib\api\fashion.test.ts" @'
import { afterEach, describe, expect, it, vi } from "vitest";
import { getRecommendations, getSkinProfile, saveSkinProfile } from "./fashion";

afterEach(() => {
  vi.unstubAllGlobals();
});

function mockFetch(body: unknown, status = 200) {
  const fn = vi.fn().mockResolvedValue({
    ok: status >= 200 && status < 300,
    status,
    statusText: "x",
    json: async () => body,
  });
  vi.stubGlobal("fetch", fn);
  return fn;
}

describe("fashion api", () => {
  it("asks for recommendations with only the choices the person made", async () => {
    const fn = mockFetch({});
    await getRecommendations("tok", { occasion: "work", weather: "hot", focus: "menswear" });
    const [url, init] = fn.mock.calls[0];
    expect(String(url)).toContain("/api/v1/fashion/recommendations");
    expect(init.method).toBe("POST");
    expect(init.headers.Authorization).toBe("Bearer tok");
    expect(JSON.parse(init.body)).toEqual({ occasion: "work", weather: "hot", focus: "menswear" });
  });

  it("never sends weight or BMI", async () => {
    const fn = mockFetch({});
    await getRecommendations("tok", { occasion: "casual", weather: "mild" });
    const text = String(fn.mock.calls[0][1].body).toLowerCase();
    expect(text).not.toContain("weight");
    expect(text).not.toContain("bmi");
  });

  it("reads and saves the undertone", async () => {
    const fn = mockFetch({ undertone: "warm" });
    await getSkinProfile("tok");
    await saveSkinProfile("tok", "warm");
    await saveSkinProfile("tok", null);
    expect(String(fn.mock.calls[0][0])).toContain("/api/v1/skin-profile");
    expect(fn.mock.calls[1][1].method).toBe("PUT");
    expect(JSON.parse(fn.mock.calls[1][1].body)).toEqual({ undertone: "warm" });
    expect(JSON.parse(fn.mock.calls[2][1].body)).toEqual({ undertone: null });
  });

  it("turns backend errors into ApiError", async () => {
    mockFetch({ error: { code: "consent_required", message: "need consent", details: null, request_id: "r" } }, 403);
    await expect(getRecommendations("tok", { occasion: "casual", weather: "mild" })).rejects.toMatchObject({
      status: 403,
      code: "consent_required",
    });
  });
});
'@

W "frontend\lib\api\fashion.ts" @'
import { apiFetch } from "./client";

export type Occasion = "casual" | "work" | "party" | "wedding" | "sports";
export type Weather = "hot" | "mild" | "cold";
export type Focus = "all" | "womenswear" | "menswear";
export type Undertone = "cool" | "warm" | "neutral";

export interface RecommendationRequest {
  occasion: Occasion;
  weather: Weather;
  focus?: Focus;
  avatar_id?: string;
}

export interface PaletteColour {
  name: string;
  hex: string;
  reason: string;
}

export interface Piece {
  slot: string;
  item_id: string;
  name: string;
  category: string;
  colour_name: string;
  colour_hex: string;
}

export interface Outfit {
  name: string;
  summary: string;
  audience: string;
  pieces: Piece[];
  reasons: string[];
  score: number;
}

export interface StyleGroup {
  category: string;
  label: string;
  items: { item_id: string; name: string; reason: string }[];
}

export interface Recommendation {
  rules_version: string;
  used: {
    occasion: string;
    weather: string;
    focus: string;
    undertone: string | null;
    skin_tone_hex: string | null;
    body_shape: string | null;
    height_band: string | null;
    styles: string[];
    categories: string[];
    budget_min: number | null;
    budget_max: number | null;
    currency: string;
  };
  palette: { best: PaletteColour[]; neutrals: PaletteColour[]; sparingly: PaletteColour[] };
  styles: StyleGroup[];
  outfits: Outfit[];
  tips: string[];
  notes: string[];
}

const authHeaders = (token: string) => ({ Authorization: `Bearer ${token}` });

export const getSkinProfile = (token: string) =>
  apiFetch<{ undertone: Undertone | null }>("/skin-profile", { headers: authHeaders(token) });

export const saveSkinProfile = (token: string, undertone: Undertone | null) =>
  apiFetch<{ undertone: Undertone | null }>("/skin-profile", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify({ undertone }),
  });

export const getRecommendations = (token: string, body: RecommendationRequest) =>
  apiFetch<Recommendation>("/fashion/recommendations", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });
'@

W "frontend\lib\fashion\fashion.test.ts" @'
import { describe, expect, it } from "vitest";
import { FOCUS_OPTIONS, OCCASION_OPTIONS, WEATHER_OPTIONS } from "./options";
import { QUIZ, computeUndertone } from "./undertone";

describe("undertone quiz", () => {
  it("has three questions with a cool, warm and neutral answer each", () => {
    expect(QUIZ).toHaveLength(3);
    for (const q of QUIZ) {
      expect(q.options.map((o) => o.value).sort()).toEqual(["cool", "neutral", "warm"]);
    }
  });

  it("returns nothing until every question is answered", () => {
    expect(computeUndertone([])).toBeNull();
    expect(computeUndertone(["warm", "warm"])).toBeNull();
    expect(computeUndertone(["warm", null, "warm"])).toBeNull();
  });

  it("returns the most common answer", () => {
    expect(computeUndertone(["warm", "warm", "warm"])).toBe("warm");
    expect(computeUndertone(["cool", "warm", "cool"])).toBe("cool");
    expect(computeUndertone(["neutral", "warm", "neutral"])).toBe("neutral");
    expect(computeUndertone(["warm", "cool", "warm"])).toBe("warm");
  });

  it("returns neutral when every answer is different", () => {
    expect(computeUndertone(["cool", "warm", "neutral"])).toBe("neutral");
    expect(computeUndertone(["warm", "neutral", "cool"])).toBe("neutral");
  });
});

describe("fashion options", () => {
  it("have unique values and labels", () => {
    for (const list of [OCCASION_OPTIONS, WEATHER_OPTIONS, FOCUS_OPTIONS]) {
      expect(new Set(list.map((o) => o.value)).size).toBe(list.length);
      expect(new Set(list.map((o) => o.label)).size).toBe(list.length);
    }
  });

  it("match the choices the server accepts", () => {
    expect(OCCASION_OPTIONS.map((o) => o.value)).toEqual(["casual", "work", "party", "wedding", "sports"]);
    expect(WEATHER_OPTIONS.map((o) => o.value)).toEqual(["hot", "mild", "cold"]);
    expect(FOCUS_OPTIONS.map((o) => o.value)).toEqual(["all", "womenswear", "menswear"]);
  });
});
'@

W "frontend\lib\fashion\options.ts" @'
import type { Focus, Occasion, Weather } from "../api/fashion";

export const OCCASION_OPTIONS: { value: Occasion; label: string }[] = [
  { value: "casual", label: "Casual" },
  { value: "work", label: "Work" },
  { value: "party", label: "Party" },
  { value: "wedding", label: "Wedding or festive" },
  { value: "sports", label: "Sports" },
];

export const WEATHER_OPTIONS: { value: Weather; label: string }[] = [
  { value: "hot", label: "Hot" },
  { value: "mild", label: "Mild" },
  { value: "cold", label: "Cold" },
];

export const FOCUS_OPTIONS: { value: Focus; label: string }[] = [
  { value: "all", label: "Everything" },
  { value: "womenswear", label: "Womenswear" },
  { value: "menswear", label: "Menswear" },
];

export const UNDERTONE_LABELS = { cool: "Cool", warm: "Warm", neutral: "Neutral" } as const;
'@

W "frontend\lib\fashion\undertone.ts" @'
import type { Undertone } from "../api/fashion";

export interface QuizQuestion {
  id: string;
  text: string;
  options: { label: string; value: Undertone }[];
}

// A quick guide, not a measurement. Only the result is ever saved, never the answers.
export const QUIZ: QuizQuestion[] = [
  {
    id: "veins",
    text: "In daylight, the veins on your inner wrist look...",
    options: [
      { label: "Mostly blue or purple", value: "cool" },
      { label: "Mostly green or olive", value: "warm" },
      { label: "A mix, hard to tell", value: "neutral" },
    ],
  },
  {
    id: "jewellery",
    text: "Which jewellery usually looks best on you?",
    options: [
      { label: "Silver or white metals", value: "cool" },
      { label: "Gold or yellow metals", value: "warm" },
      { label: "Both look fine", value: "neutral" },
    ],
  },
  {
    id: "sun",
    text: "In the sun, your skin usually...",
    options: [
      { label: "Burns easily and turns pink or red", value: "cool" },
      { label: "Tans easily to a golden or bronze shade", value: "warm" },
      { label: "Burns first, then tans", value: "neutral" },
    ],
  },
];

// The most common answer wins. If every answer is different, neutral is the fairest result.
// Returns null until every question is answered.
export function computeUndertone(answers: (Undertone | null)[]): Undertone | null {
  if (answers.length !== QUIZ.length || answers.some((a) => a === null)) return null;
  const counts: Record<Undertone, number> = { cool: 0, warm: 0, neutral: 0 };
  for (const a of answers) {
    if (a) counts[a] += 1;
  }
  const top = Math.max(counts.cool, counts.warm, counts.neutral);
  const winners = (Object.keys(counts) as Undertone[]).filter((k) => counts[k] === top);
  return winners.length === 1 ? winners[0] : "neutral";
}
'@

Push-Location (Join-Path $root "backend")
Write-Host "[2/6] Updating database tables (alembic upgrade head)..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m alembic upgrade head
$migrationOk = ($LASTEXITCODE -eq 0)

Write-Host "[3/6] Running backend tests..." -ForegroundColor Cyan
& .\.venv\Scripts\python.exe -m pytest
$backendOk = ($LASTEXITCODE -eq 0)

$dbOk = $false
if ($migrationOk) {
  Write-Host "[4/6] Checking tables and security in the real database..." -ForegroundColor Cyan
  $env:RUN_DB_TESTS = "1"
  & .\.venv\Scripts\python.exe -m pytest tests/test_db_integration.py
  $dbOk = ($LASTEXITCODE -eq 0)
  Remove-Item Env:RUN_DB_TESTS -ErrorAction SilentlyContinue
}
Pop-Location

Push-Location (Join-Path $root "frontend")
Write-Host "[5/6] Checking TypeScript types (npx tsc --noEmit)..." -ForegroundColor Cyan
& npx.cmd tsc --noEmit
$typesOk = ($LASTEXITCODE -eq 0)

Write-Host "[6/6] Running frontend tests..." -ForegroundColor Cyan
& npm.cmd test
$frontendOk = ($LASTEXITCODE -eq 0)
Pop-Location

function Show($label, $ok) { Write-Host ($label + ": " + $(if ($ok) { "PASSED" } else { "FAILED" })) }
Write-Host ""
Write-Host "================ RESULT ================" -ForegroundColor Cyan
Show "Database migration        " $migrationOk
Show "Tables/security in DB      " $dbOk
Show "Backend tests              " $backendOk
Show "TypeScript type check      " $typesOk
Show "Frontend tests             " $frontendOk
Write-Host ""
Write-Host "NEXT STEPS" -ForegroundColor Yellow
Write-Host "1. Restart the backend: cd backend ; uvicorn app.main:app --reload"
Write-Host "2. Restart the frontend: cd frontend ; npm run dev"
Write-Host "3. Open http://localhost:3000/fashion (or the Fashion ideas button on the dashboard)."
Write-Host "4. Then: git add . ; git commit -m 'feat: sprint 6 fashion recommendations' ; git push"