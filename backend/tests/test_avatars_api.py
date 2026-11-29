import copy

from sqlalchemy import func, select

from app.models.avatar import Avatar, AvatarVersion
from tests.conftest import CONSENT, USER_B, VALID_PROFILE

BASE_PARAMS = {
    "schema_version": 2,
    "body": {
        "height_cm": 172,
        "weight_kg": 68,
        "shoulder_cm": 44,
        "chest_cm": 94,
        "waist_cm": 80,
        "hip_cm": 96,
        "arm_ratio": 0.5,
        "leg_ratio": 0.5,
        "torso_ratio": 0.5,
        "body_shape": "custom",
    },
    "face": {
        "face_shape": "custom",
        "face_width": 0.5,
        "face_length": 0.5,
        "forehead": 0.5,
        "jaw": 0.5,
        "chin": 0.5,
        "eye_shape": "round",
        "eye_size": 0.5,
        "eye_spacing": 0.5,
        "eyebrow_shape": "straight",
        "nose_shape": "straight",
        "nose_width": 0.5,
        "lip_shape": "balanced",
        "lip_size": 0.5,
    },
    "appearance": {
        "skin_tone": "#C68642",
        "hair_style": "short",
        "hair_length": 0.5,
        "hair_color": "#2B1B12",
        "facial_hair": "none",
    },
}


def params(**body):
    p = copy.deepcopy(BASE_PARAMS)
    p["body"].update(body)
    return p


def consent(ctx, granted=True):
    ctx.client.post("/api/v1/consents", json=dict(CONSENT, granted=granted))


def create(ctx, name="My twin", make_active=None, **body):
    payload = {"name": name, "params": params(**body)}
    if make_active is not None:
        payload["make_active"] = make_active
    return ctx.client.post("/api/v1/avatars", json=payload)


def avatars(ctx):
    return ctx.client.get("/api/v1/avatars").json()


# ---------------- create and read ----------------


def test_list_is_empty_at_first(ctx):
    assert avatars(ctx) == []


def test_saving_needs_consent(ctx):
    r = create(ctx)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_first_avatar_is_active_and_roundtrips(ctx):
    consent(ctx)
    r = create(ctx, name="  My twin  ")
    assert r.status_code == 201
    body = r.json()
    assert body["name"] == "My twin"
    assert body["is_active"] is True
    assert body["params"] == params()
    got = ctx.client.get(f"/api/v1/avatars/{body['id']}")
    assert got.status_code == 200
    assert got.json()["params"] == params()


def test_new_avatar_becomes_active_by_default(ctx):
    consent(ctx)
    first = create(ctx, name="A").json()
    second = create(ctx, name="B").json()
    by_id = {a["id"]: a for a in avatars(ctx)}
    assert by_id[first["id"]]["is_active"] is False
    assert by_id[second["id"]]["is_active"] is True


def test_new_avatar_can_stay_inactive(ctx):
    consent(ctx)
    first = create(ctx, name="A").json()
    second = create(ctx, name="B", make_active=False).json()
    by_id = {a["id"]: a for a in avatars(ctx)}
    assert by_id[first["id"]]["is_active"] is True
    assert by_id[second["id"]]["is_active"] is False


def test_active_avatar_is_listed_first(ctx):
    consent(ctx)
    create(ctx, name="A")
    create(ctx, name="B", make_active=False)
    assert avatars(ctx)[0]["is_active"] is True


def test_at_most_ten_avatars(ctx):
    consent(ctx)
    for i in range(10):
        assert create(ctx, name=f"A{i}").status_code == 201
    r = create(ctx, name="one too many")
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "avatar_limit_reached"
    assert len(avatars(ctx)) == 10


# ---------------- validation ----------------


def test_invalid_avatars_are_rejected(ctx):
    consent(ctx)
    good = params()

    def bad(mutate):
        p = copy.deepcopy(good)
        mutate(p)
        return ctx.client.post("/api/v1/avatars", json={"name": "x", "params": p})

    cases = {
        "old schema version": lambda p: p.update(schema_version=1),
        "unknown top-level field": lambda p: p.update(extra="x"),
        "unknown body field": lambda p: p["body"].update(wings=2),
        "height too tall": lambda p: p["body"].update(height_cm=300),
        "height too short": lambda p: p["body"].update(height_cm=100),
        "negative ratio": lambda p: p["body"].update(arm_ratio=-0.1),
        "unknown body shape": lambda p: p["body"].update(body_shape="banana"),
        "unknown face shape": lambda p: p["face"].update(face_shape="banana"),
        "face slider above 1": lambda p: p["face"].update(jaw=1.5),
        "bad skin colour": lambda p: p["appearance"].update(skin_tone="red"),
        "bad hair colour": lambda p: p["appearance"].update(hair_color="#12345"),
        "unknown hair style": lambda p: p["appearance"].update(hair_style="mohawk"),
        "missing body": lambda p: p.pop("body"),
        "missing face field": lambda p: p["face"].pop("chin"),
    }
    for label, mutate in cases.items():
        r = bad(mutate)
        assert r.status_code == 422, label
        assert r.json()["error"]["code"] == "validation_error", label
    assert avatars(ctx) == []


def test_name_rules(ctx):
    consent(ctx)
    for name in ["", "   ", "x" * 61]:
        r = ctx.client.post("/api/v1/avatars", json={"name": name, "params": params()})
        assert r.status_code == 422, repr(name)
    assert ctx.client.post("/api/v1/avatars", json={"name": "x" * 60, "params": params()}).status_code == 201


def test_unknown_and_malformed_ids(ctx):
    consent(ctx)
    missing = "00000000-0000-0000-0000-000000000000"
    assert ctx.client.get(f"/api/v1/avatars/{missing}").status_code == 404
    assert ctx.client.get(f"/api/v1/avatars/{missing}").json()["error"]["code"] == "avatar_not_found"
    assert ctx.client.get("/api/v1/avatars/not-a-uuid").status_code == 422


# ---------------- update and history ----------------


def test_name_only_update_keeps_numbers_and_adds_no_version(ctx):
    consent(ctx)
    a = create(ctx).json()
    r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"name": "Renamed"})
    assert r.status_code == 200
    assert r.json()["name"] == "Renamed"
    assert r.json()["params"] == params()
    assert ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json() == []


def test_update_with_empty_body_is_rejected(ctx):
    consent(ctx)
    a = create(ctx).json()
    assert ctx.client.put(f"/api/v1/avatars/{a['id']}", json={}).status_code == 422
    assert ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"name": None}).status_code == 422


def test_changing_numbers_keeps_the_previous_version(ctx):
    consent(ctx)
    a = create(ctx, height_cm=172).json()
    r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=180)})
    assert r.status_code == 200
    assert r.json()["params"]["body"]["height_cm"] == 180

    versions = ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json()
    assert len(versions) == 1
    with ctx.session() as db:
        stored = db.scalars(select(AvatarVersion)).one()
        assert stored.params["body"]["height_cm"] == 172


def test_saving_identical_numbers_adds_no_version(ctx):
    consent(ctx)
    a = create(ctx).json()
    ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params()})
    assert ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json() == []


def test_only_the_newest_twenty_versions_are_kept(ctx):
    consent(ctx)
    a = create(ctx).json()
    for i in range(25):
        r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=150 + i)})
        assert r.status_code == 200
    assert len(ctx.client.get(f"/api/v1/avatars/{a['id']}/versions").json()) == 20


def test_updating_needs_consent(ctx):
    consent(ctx)
    a = create(ctx).json()
    consent(ctx, granted=False)
    r = ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"name": "New"})
    assert r.status_code == 403


# ---------------- activate and delete ----------------


def test_activating_switches_the_active_avatar(ctx):
    consent(ctx)
    a = create(ctx, name="A").json()
    b = create(ctx, name="B").json()
    r = ctx.client.post(f"/api/v1/avatars/{a['id']}/activate")
    assert r.status_code == 200
    assert r.json()["is_active"] is True
    active = [x["id"] for x in avatars(ctx) if x["is_active"]]
    assert active == [a["id"]]
    assert b["id"] not in active


def test_activating_an_active_avatar_changes_nothing(ctx):
    consent(ctx)
    a = create(ctx).json()
    assert ctx.client.post(f"/api/v1/avatars/{a['id']}/activate").status_code == 200
    assert [x["id"] for x in avatars(ctx) if x["is_active"]] == [a["id"]]


def test_deleting_the_active_avatar_activates_another(ctx):
    consent(ctx)
    a = create(ctx, name="A").json()
    create(ctx, name="B")
    create(ctx, name="C")
    ctx.client.post(f"/api/v1/avatars/{a['id']}/activate")
    assert ctx.client.delete(f"/api/v1/avatars/{a['id']}").status_code == 200
    remaining = avatars(ctx)
    assert len(remaining) == 2
    assert a["id"] not in [x["id"] for x in remaining]
    assert len([x for x in remaining if x["is_active"]]) == 1


def test_deleting_an_inactive_avatar_keeps_the_active_one(ctx):
    consent(ctx)
    a = create(ctx, name="A").json()
    b = create(ctx, name="B", make_active=False).json()
    assert ctx.client.delete(f"/api/v1/avatars/{b['id']}").status_code == 200
    remaining = avatars(ctx)
    assert [x["id"] for x in remaining] == [a["id"]]
    assert remaining[0]["is_active"] is True


def test_deleting_the_last_avatar_leaves_none(ctx):
    consent(ctx)
    a = create(ctx).json()
    assert ctx.client.delete(f"/api/v1/avatars/{a['id']}").status_code == 200
    assert avatars(ctx) == []


def test_deleting_removes_history_and_works_without_consent(ctx):
    consent(ctx)
    a = create(ctx).json()
    ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=190)})
    consent(ctx, granted=False)
    assert ctx.client.delete(f"/api/v1/avatars/{a['id']}").status_code == 200
    with ctx.session() as db:
        assert db.scalar(select(func.count()).select_from(AvatarVersion)) == 0
        assert db.scalar(select(func.count()).select_from(Avatar)) == 0


# ---------------- privacy ----------------


def test_nobody_can_reach_another_persons_avatars(ctx):
    consent(ctx)
    a = create(ctx).json()

    ctx.login(USER_B)
    consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    assert avatars(ctx) == []
    url = f"/api/v1/avatars/{a['id']}"
    assert ctx.client.get(url).status_code == 404
    assert ctx.client.put(url, json={"name": "Hacked"}).status_code == 404
    assert ctx.client.post(f"{url}/activate").status_code == 404
    assert ctx.client.delete(url).status_code == 404
    assert ctx.client.get(f"{url}/versions").status_code == 404

    ctx.login(None)
    assert ctx.client.get("/api/v1/avatars").status_code == 401


def test_each_person_has_their_own_active_avatar(ctx):
    consent(ctx)
    create(ctx, name="A's twin")
    ctx.login(USER_B)
    consent(ctx)
    b = create(ctx, name="B's twin").json()
    assert b["is_active"] is True


def test_deleting_the_account_removes_avatars_and_history(ctx, monkeypatch):
    monkeypatch.setattr("app.services.accounts.delete_auth_user", lambda user_id, settings: None)
    consent(ctx)
    a = create(ctx).json()
    ctx.client.put(f"/api/v1/avatars/{a['id']}", json={"params": params(height_cm=190)})

    assert ctx.client.delete("/api/v1/me").status_code == 200
    assert avatars(ctx) == []
    with ctx.session() as db:
        assert db.scalar(select(func.count()).select_from(AvatarVersion)) == 0
        assert db.scalar(select(func.count()).select_from(Avatar)) == 0