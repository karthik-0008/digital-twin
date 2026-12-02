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