import os
import subprocess
import sys
from datetime import UTC, datetime
from pathlib import Path

import httpx
import pytest
from sqlalchemy import text

from app.adapters.opinet import OpinetPriceSource
from app.core.db import make_engine, make_session_factory
from app.core.quota import PgQuota, QuotaExceeded
from app.jobs.collect import collect_general
from tests.conftest import FIXTURES

pytestmark = pytest.mark.integration
BACKEND = Path(__file__).parents[2]
GRID = [(310000.0, 552000.0)]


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
        await s.execute(text("TRUNCATE prices, stations, api_quota"))
    yield sf
    await engine.dispose()


def _read(name: str) -> str:
    return (FIXTURES / name).read_text(encoding="utf-8")


async def test_quota_blocks_at_limit_without_overcounting(sessions):
    q = PgQuota(sessions, {"opinet": 2})
    await q.acquire("opinet")
    await q.acquire("opinet")
    with pytest.raises(QuotaExceeded):
        await q.acquire("opinet")
    with pytest.raises(QuotaExceeded):
        await q.acquire("opinet")
    async with sessions() as s:
        n = (await s.execute(text("SELECT count FROM api_quota WHERE provider = 'opinet'"))).scalar()
    assert n == 2


async def test_collect_loads_fixture_region(sessions):
    calls = {"n": 0}

    def handler(req: httpx.Request):
        calls["n"] += 1
        p = req.url.params
        if req.url.path.endswith("aroundAll.do"):
            name = "opinet_around_gasoline.json" if p["prodcd"] == "B027" else "opinet_around_diesel.json"
            return httpx.Response(200, text=_read(name))
        if p["id"] == "A0001257":
            return httpx.Response(200, text=_read("opinet_detail_1.json"))
        return httpx.Response(404)

    quota = PgQuota(sessions, {"opinet": 1000})
    client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    src = OpinetPriceSource("KEY", quota, client)
    now = datetime(2026, 11, 19, 6, 30, tzinfo=UTC)
    rep = await collect_general(src, sessions, GRID, now=now)

    async with sessions() as s:
        n_st = (await s.execute(text("SELECT count(*) FROM stations"))).scalar()
        n_pr = (await s.execute(text("SELECT count(*) FROM prices"))).scalar()
        row = (
            await s.execute(
                text(
                    "SELECT address, has_carwash, ST_SRID(geom), "
                    "ST_Distance(geom, ST_Transform(ST_SetSRID(ST_MakePoint(lon, lat), 4326), 5179)) "
                    "FROM stations WHERE id = 'A0001257'"
                )
            )
        ).one()
        used = (await s.execute(text("SELECT count FROM api_quota"))).scalar()
    assert n_st >= 47 and n_pr >= 94
    assert row[0] == "서울 성북구 보문로 27 (보문동7가)" and row[1] is True
    assert row[2] == 5179 and row[3] < 0.01
    assert rep.details_fetched == 1 and len(rep.failures) == n_st - 1
    assert used == calls["n"]

    # 재실행해도 주유소 행이 늘지 않는다
    await collect_general(src, sessions, GRID, now=now)
    async with sessions() as s:
        assert (await s.execute(text("SELECT count(*) FROM stations"))).scalar() == n_st


async def test_collect_makes_zero_calls_when_quota_exhausted(sessions):
    calls = []

    def handler(req):
        calls.append(1)
        return httpx.Response(200)

    quota = PgQuota(sessions, {"opinet": 0})
    client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    rep = await collect_general(OpinetPriceSource("KEY", quota, client), sessions, GRID)
    assert calls == [] and rep.quota_stopped
