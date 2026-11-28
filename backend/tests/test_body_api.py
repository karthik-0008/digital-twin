from tests.conftest import CONSENT, USER_B, VALID_PROFILE

GOOD_MEASUREMENTS = {"height_cm": 172, "weight_kg": 68}
GOOD_PREFS = {
    "clothing_styles": ["casual", "formal"],
    "categories": ["shirts", "jeans"],
    "budget_min": 500,
    "budget_max": 3000,
    "currency": "INR",
}


def setup_profile(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)


# ---------------- measurements ----------------


def test_measurements_empty_before_saving(ctx):
    r = ctx.client.get("/api/v1/measurements")
    assert r.status_code == 200
    assert r.json() == {"height_cm": None, "weight_kg": None, "bmi": None}


def test_measurements_need_a_profile(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "profile_not_found"


def test_measurements_need_consent(ctx):
    setup_profile(ctx)
    ctx.client.post("/api/v1/consents", json=dict(CONSENT, granted=False))
    r = ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_measurements_roundtrip_with_bmi(ctx):
    setup_profile(ctx)
    r = ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    assert r.status_code == 200
    assert r.json() == {"height_cm": 172.0, "weight_kg": 68.0, "bmi": 23.0}
    assert ctx.client.get("/api/v1/measurements").json()["bmi"] == 23.0


def test_inputs_are_rounded_to_one_decimal(ctx):
    setup_profile(ctx)
    r = ctx.client.put("/api/v1/measurements", json={"height_cm": 172.46, "weight_kg": 68.04})
    assert r.json()["height_cm"] == 172.5
    assert r.json()["weight_kg"] == 68.0


def test_out_of_range_measurements_are_rejected(ctx):
    setup_profile(ctx)
    bad = [
        {"height_cm": 99, "weight_kg": 68},
        {"height_cm": 251, "weight_kg": 68},
        {"height_cm": 172, "weight_kg": 19},
        {"height_cm": 172, "weight_kg": 301},
        {"height_cm": "tall", "weight_kg": 68},
        {"height_cm": 172},
    ]
    for body in bad:
        r = ctx.client.put("/api/v1/measurements", json=body)
        assert r.status_code == 422, body
        assert r.json()["error"]["code"] == "validation_error"


def test_saving_profile_basics_keeps_measurements(ctx):
    setup_profile(ctx)
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="Changed"))
    assert ctx.client.get("/api/v1/measurements").json()["height_cm"] == 172.0


def test_me_includes_measurements_and_bmi(ctx):
    setup_profile(ctx)
    before = ctx.client.get("/api/v1/me").json()
    assert before["measurements"]["bmi"] is None
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    after = ctx.client.get("/api/v1/me").json()
    assert after["measurements"] == {"height_cm": 172.0, "weight_kg": 68.0, "bmi": 23.0}


def test_measurements_are_private_to_each_user(ctx):
    setup_profile(ctx)
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/measurements").json()["bmi"] is None


# ---------------- preferences ----------------


def test_preferences_default_to_empty(ctx):
    r = ctx.client.get("/api/v1/preferences")
    assert r.status_code == 200
    assert r.json() == {
        "clothing_styles": [],
        "categories": [],
        "budget_min": None,
        "budget_max": None,
        "currency": "INR",
    }
    assert ctx.client.get("/api/v1/me").json()["preferences"] is None


def test_preferences_need_consent(ctx):
    r = ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    assert r.status_code == 403


def test_preferences_roundtrip(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    assert r.status_code == 200
    assert r.json() == GOOD_PREFS
    assert ctx.client.get("/api/v1/preferences").json() == GOOD_PREFS
    assert ctx.client.get("/api/v1/me").json()["preferences"] == GOOD_PREFS


def test_preferences_update_replaces_previous_values(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    r = ctx.client.put("/api/v1/preferences", json={"clothing_styles": ["sporty"], "currency": "USD"})
    assert r.json()["clothing_styles"] == ["sporty"]
    assert r.json()["categories"] == []
    assert r.json()["budget_min"] is None
    assert r.json()["currency"] == "USD"


def test_preferences_remove_duplicates(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put(
        "/api/v1/preferences", json={"clothing_styles": ["casual", "casual", "formal"]}
    )
    assert r.json()["clothing_styles"] == ["casual", "formal"]


def test_invalid_preferences_are_rejected(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    bad = [
        {"clothing_styles": ["pirate"]},
        {"categories": ["hats"]},
        {"currency": "XYZ"},
        {"budget_min": -1},
        {"budget_min": 5000, "budget_max": 1000},
        {"budget_max": 10_000_001},
    ]
    for body in bad:
        r = ctx.client.put("/api/v1/preferences", json=body)
        assert r.status_code == 422, body


def test_equal_min_and_max_budget_is_allowed(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    r = ctx.client.put("/api/v1/preferences", json={"budget_min": 1000, "budget_max": 1000})
    assert r.status_code == 200


def test_preferences_are_private_to_each_user(ctx):
    ctx.client.post("/api/v1/consents", json=CONSENT)
    ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)
    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/preferences").json()["clothing_styles"] == []


def test_delete_account_removes_measurements_and_preferences(ctx, monkeypatch):
    monkeypatch.setattr("app.services.accounts.delete_auth_user", lambda user_id, settings: None)
    setup_profile(ctx)
    ctx.client.put("/api/v1/measurements", json=GOOD_MEASUREMENTS)
    ctx.client.put("/api/v1/preferences", json=GOOD_PREFS)

    assert ctx.client.delete("/api/v1/me").status_code == 200
    assert ctx.client.get("/api/v1/measurements").json()["bmi"] is None
    assert ctx.client.get("/api/v1/preferences").json()["clothing_styles"] == []
    assert ctx.client.get("/api/v1/profile").status_code == 404