import httpx
import pytest

from app.core.auth import verify_token
from app.core.errors import AppError
from tests.conftest import make_settings

USER_ID = "11111111-1111-1111-1111-111111111111"


class FakeResponse:
    def __init__(self, status_code, payload=None):
        self.status_code = status_code
        self._payload = payload

    def json(self):
        if self._payload is None:
            raise ValueError("no json")
        return self._payload


def patch_get(monkeypatch, response=None, error=None):
    calls = []

    def fake_get(url, headers=None, timeout=None):
        calls.append((url, headers))
        if error is not None:
            raise error
        return response

    monkeypatch.setattr("app.core.auth.httpx.get", fake_get)
    return calls


def test_valid_token_returns_user(monkeypatch):
    calls = patch_get(monkeypatch, FakeResponse(200, {"id": USER_ID, "email": "a@b.com"}))
    user = verify_token("tok", make_settings(supabase_url="https://example.supabase.co/"))
    assert str(user.id) == USER_ID
    assert user.email == "a@b.com"
    url, headers = calls[0]
    assert url == "https://example.supabase.co/auth/v1/user"
    assert headers["Authorization"] == "Bearer tok"
    assert headers["apikey"] == "anon"


def test_rejected_token_is_401(monkeypatch):
    patch_get(monkeypatch, FakeResponse(401, {}))
    with pytest.raises(AppError) as exc:
        verify_token("bad", make_settings())
    assert exc.value.code == "invalid_token"
    assert exc.value.status_code == 401


def test_network_error_is_503(monkeypatch):
    patch_get(monkeypatch, error=httpx.ConnectError("boom"))
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings())
    assert exc.value.code == "auth_unavailable"
    assert exc.value.status_code == 503


def test_unexpected_status_is_503(monkeypatch):
    patch_get(monkeypatch, FakeResponse(500, {}))
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings())
    assert exc.value.code == "auth_unavailable"


def test_payload_without_id_is_401(monkeypatch):
    patch_get(monkeypatch, FakeResponse(200, {"email": "a@b.com"}))
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings())
    assert exc.value.code == "invalid_token"


def test_missing_configuration_is_503():
    with pytest.raises(AppError) as exc:
        verify_token("tok", make_settings(supabase_url=None, supabase_anon_key=None))
    assert exc.value.code == "auth_not_configured"


def test_request_without_token_is_401(raw):
    r = raw.client.get("/api/v1/me")
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "not_authenticated"


def test_request_with_bad_token_is_401(raw, monkeypatch):
    patch_get(monkeypatch, FakeResponse(401, {}))
    r = raw.client.get("/api/v1/me", headers={"Authorization": "Bearer nope"})
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "invalid_token"


def test_request_with_good_token_works(raw, monkeypatch):
    patch_get(monkeypatch, FakeResponse(200, {"id": USER_ID, "email": "a@b.com"}))
    r = raw.client.get("/api/v1/me", headers={"Authorization": "Bearer good"})
    assert r.status_code == 200
    assert r.json()["id"] == USER_ID
    assert r.json()["profile"] is None