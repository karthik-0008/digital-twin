import os

import pytest
from sqlalchemy import text

from app.core.config import get_settings
from app.db.session import get_engine


@pytest.mark.skipif(
    os.getenv("RUN_DB_TESTS") != "1",
    reason="set RUN_DB_TESTS=1 to run against the real database",
)
def test_tables_exist_with_row_level_security():
    url = get_settings().sqlalchemy_url
    assert url, "DATABASE_URL is not set"
    query = text(
        "select relname, relrowsecurity from pg_class "
        "where relname in ('profiles', 'consents') and relnamespace = 'public'::regnamespace"
    )
    with get_engine(url).connect() as conn:
        found = {row[0]: row[1] for row in conn.execute(query)}
    assert found == {"profiles": True, "consents": True}