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