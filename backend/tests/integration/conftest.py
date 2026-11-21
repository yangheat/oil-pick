"""통합 테스트 공통: 개발 DB와 분리된 oilpick_test DB."""
import os
import subprocess
import sys
from pathlib import Path

import pytest
from sqlalchemy import text

from app.core.db import make_engine, make_session_factory

BACKEND = Path(__file__).parents[2]


TEST_DB = "oilpick_test"


async def _ensure_test_db() -> str:
    """개발 DB의 데이터를 지우지 않도록 별도 DB를 쓴다."""
    import asyncpg

    from app.core.config import get_settings

    base = get_settings().database_url.replace("postgresql+asyncpg://", "postgresql://")
    base = base.split("?")[0].rsplit("/", 1)[0]
    conn = await asyncpg.connect(base + "/postgres", ssl=False)
    try:
        if not await conn.fetchval("SELECT 1 FROM pg_database WHERE datname = $1", TEST_DB):
            await conn.execute(f"CREATE DATABASE {TEST_DB}")
    finally:
        await conn.close()
    return base.replace("postgresql://", "postgresql+asyncpg://") + "/" + TEST_DB


@pytest.fixture
async def sessions(monkeypatch):
    monkeypatch.setenv("DATABASE_URL", await _ensure_test_db())
    subprocess.run(
        [sys.executable, "-m", "alembic", "upgrade", "head"],
        cwd=BACKEND, check=True, env=os.environ,
    )
    engine = make_engine()
    sf = make_session_factory(engine)
    async with sf() as s, s.begin():
        await s.execute(text("TRUNCATE prices, stations, api_quota, events"))
    yield sf
    await engine.dispose()
