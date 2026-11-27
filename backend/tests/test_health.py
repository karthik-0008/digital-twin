from fastapi.testclient import TestClient

from app.core.config import Settings, get_settings
from app.main import create_app


def make_client(database_url: str | None = None) -> TestClient:
    app = create_app(Settings(_env_file=None, database_url=database_url))
    app.dependency_overrides[get_settings] = lambda: Settings(
        _env_file=None, database_url=database_url
    )
    return TestClient(app)


def test_health_ok():
    r = make_client().get("/api/v1/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_legacy_health_still_works():
    r = make_client().get("/health")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_request_id_header_is_returned():
    r = make_client().get("/api/v1/health")
    assert len(r.headers["x-request-id"]) > 0


def test_valid_incoming_request_id_is_kept():
    r = make_client().get("/api/v1/health", headers={"X-Request-ID": "abc-123"})
    assert r.headers["x-request-id"] == "abc-123"


def test_invalid_incoming_request_id_is_replaced():
    r = make_client().get("/api/v1/health", headers={"X-Request-ID": "bad id!"})
    assert r.headers["x-request-id"] != "bad id!"


def test_unknown_route_uses_standard_error_format():
    r = make_client().get("/api/v1/nope")
    body = r.json()
    assert r.status_code == 404
    assert body["error"]["code"] == "http_error"
    assert body["error"]["request_id"] == r.headers["x-request-id"]


def test_db_health_without_database_url_returns_503():
    r = make_client(database_url=None).get("/api/v1/health/db")
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "database_not_configured"


def test_db_health_with_unreachable_database_returns_503_without_leaking_details():
    r = make_client(
        database_url="postgresql://user:secret@127.0.0.1:1/none?connect_timeout=1"
    ).get("/api/v1/health/db")
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "database_unavailable"
    assert "secret" not in r.text