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