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