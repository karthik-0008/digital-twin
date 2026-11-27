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


def test_defaults():
    s = Settings(_env_file=None)
    assert s.frontend_origin == "http://localhost:3000"
    assert s.database_url is None