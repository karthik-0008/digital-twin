from app.core.config import Settings, normalize_database_url


def test_normalize_supabase_url():
    assert (
        normalize_database_url("postgresql://u:p@host:5432/db")
        == "postgresql+psycopg://u:p@host:5432/db"
    )


def test_normalize_postgres_scheme():
    assert normalize_database_url("postgres://u:p@h/db") == "postgresql+psycopg://u:p@h/db"


def test_normalize_keeps_existing_driver():
    url = "postgresql+psycopg://u:p@h/db"
    assert normalize_database_url(url) == url


def test_normalize_empty_is_none():
    assert normalize_database_url(None) is None
    assert normalize_database_url("") is None


def test_defaults(monkeypatch):
    for name in (
        "DATABASE_URL",
        "FRONTEND_ORIGIN",
        "ENVIRONMENT",
        "LOG_LEVEL",
        "SUPABASE_URL",
        "SUPABASE_ANON_KEY",
        "SUPABASE_SERVICE_ROLE_KEY",
    ):
        monkeypatch.delenv(name, raising=False)
    s = Settings(_env_file=None)
    assert s.frontend_origin == "http://localhost:3000"
    assert s.database_url is None
    assert s.supabase_url is None
    assert s.supabase_base_url is None


def test_supabase_base_url_strips_trailing_slash():
    s = Settings(_env_file=None, supabase_url="https://x.supabase.co/")
    assert s.supabase_base_url == "https://x.supabase.co"