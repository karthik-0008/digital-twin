from functools import lru_cache

from sqlalchemy import create_engine, text
from sqlalchemy.engine import Engine


@lru_cache
def get_engine(url: str) -> Engine:
    return create_engine(url, pool_pre_ping=True)


def check_connection(url: str) -> None:
    with get_engine(url).connect() as conn:
        conn.execute(text("select 1"))