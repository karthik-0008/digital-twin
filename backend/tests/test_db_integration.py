import os

import pytest
from sqlalchemy import text

from app.core.config import get_settings
from app.db.session import get_engine

needs_db = pytest.mark.skipif(
    os.getenv("RUN_DB_TESTS") != "1",
    reason="set RUN_DB_TESTS=1 to run against the real database",
)


def _query(sql: str):
    url = get_settings().sqlalchemy_url
    assert url, "DATABASE_URL is not set"
    with get_engine(url).connect() as conn:
        return list(conn.execute(text(sql)))


@needs_db
def test_tables_exist_with_row_level_security():
    rows = _query(
        "select relname, relrowsecurity from pg_class "
        "where relname in ('profiles', 'consents', 'preferences', 'avatars', 'avatar_versions', 'skin_profiles') "
        "and relnamespace = 'public'::regnamespace"
    )
    found = {row[0]: row[1] for row in rows}
    assert found == {
        "profiles": True,
        "consents": True,
        "preferences": True,
        "avatars": True,
        "avatar_versions": True,
        "skin_profiles": True,
    }


@needs_db
def test_profiles_has_measurement_columns():
    rows = _query(
        "select column_name from information_schema.columns "
        "where table_schema = 'public' and table_name = 'profiles'"
    )
    assert {"height_cm", "weight_kg"} <= {row[0] for row in rows}


@needs_db
def test_database_allows_only_one_active_avatar_per_person():
    rows = _query(
        "select indexdef from pg_indexes "
        "where schemaname = 'public' and indexname = 'uq_avatars_one_active'"
    )
    assert rows, "partial unique index is missing"
    definition = rows[0][0].upper()
    assert "UNIQUE" in definition and "WHERE" in definition