from app.core.config import get_settings
from tests.conftest import CONSENT, USER_B, VALID_PROFILE, make_settings


def give_consent(ctx, granted=True):
    body = dict(CONSENT, granted=granted)
    return ctx.client.post("/api/v1/consents", json=body)


def test_new_user_has_no_profile_and_no_consent(ctx):
    r = ctx.client.get("/api/v1/me")
    assert r.status_code == 200
    body = r.json()
    assert body["profile"] is None
    assert body["data_processing_consent"] is False


def test_profile_requires_consent(ctx):
    r = ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    assert r.status_code == 403
    assert r.json()["error"]["code"] == "consent_required"


def test_consent_then_profile_roundtrip(ctx):
    assert give_consent(ctx).status_code == 201
    r = ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    assert r.status_code == 200
    assert r.json()["name"] == "Asha"

    got = ctx.client.get("/api/v1/profile")
    assert got.status_code == 200
    assert got.json()["country"] == "India"

    me = ctx.client.get("/api/v1/me").json()
    assert me["data_processing_consent"] is True
    assert me["profile"]["age"] == 25
    assert me["email"] == "a@example.com"


def test_profile_not_found_before_creation(ctx):
    r = ctx.client.get("/api/v1/profile")
    assert r.status_code == 404
    assert r.json()["error"]["code"] == "profile_not_found"


def test_profile_update_changes_existing_row(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="Asha K", age=26))
    assert r.status_code == 200
    got = ctx.client.get("/api/v1/profile").json()
    assert got["name"] == "Asha K"
    assert got["age"] == 26


def test_name_is_trimmed(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="  Asha  "))
    assert r.json()["name"] == "Asha"


def test_gender_is_optional(ctx):
    give_consent(ctx)
    body = {"name": "Asha", "age": 30, "country": "India"}
    r = ctx.client.put("/api/v1/profile", json=body)
    assert r.status_code == 200
    assert r.json()["gender"] is None


def test_under_18_is_rejected(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, age=17))
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "validation_error"


def test_invalid_gender_is_rejected(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, gender="banana"))
    assert r.status_code == 422


def test_empty_name_is_rejected(ctx):
    give_consent(ctx)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="   "))
    assert r.status_code == 422


def test_withdrawing_consent_blocks_further_saves(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    give_consent(ctx, granted=False)
    r = ctx.client.put("/api/v1/profile", json=dict(VALID_PROFILE, name="New"))
    assert r.status_code == 403
    assert ctx.client.get("/api/v1/me").json()["data_processing_consent"] is False


def test_unknown_consent_type_is_rejected(ctx):
    r = ctx.client.post("/api/v1/consents", json={"type": "marketing", "version": "1", "granted": True})
    assert r.status_code == 422


def test_consent_history_is_kept(ctx):
    give_consent(ctx)
    give_consent(ctx, granted=False)
    rows = ctx.client.get("/api/v1/consents").json()
    assert len(rows) == 2
    assert rows[0]["granted"] is False  # newest first


def test_users_cannot_see_each_others_data(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)

    ctx.login(USER_B)
    assert ctx.client.get("/api/v1/profile").status_code == 404
    assert ctx.client.get("/api/v1/consents").json() == []
    me = ctx.client.get("/api/v1/me").json()
    assert me["profile"] is None
    assert me["data_processing_consent"] is False


def test_delete_account_removes_data(ctx, monkeypatch):
    deleted = []
    monkeypatch.setattr(
        "app.services.accounts.delete_auth_user", lambda user_id, settings: deleted.append(user_id)
    )
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)

    r = ctx.client.delete("/api/v1/me")
    assert r.status_code == 200
    assert r.json() == {"status": "deleted"}
    assert len(deleted) == 1
    assert ctx.client.get("/api/v1/profile").status_code == 404
    assert ctx.client.get("/api/v1/consents").json() == []


def test_delete_account_without_service_key_changes_nothing(ctx):
    give_consent(ctx)
    ctx.client.put("/api/v1/profile", json=VALID_PROFILE)
    ctx.app.dependency_overrides[get_settings] = lambda: make_settings(supabase_service_role_key=None)

    r = ctx.client.delete("/api/v1/me")
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "account_deletion_not_configured"
    assert ctx.client.get("/api/v1/profile").status_code == 200