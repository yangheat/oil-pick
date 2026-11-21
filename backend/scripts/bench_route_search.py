"""로컬 p95 측정 (SPEC 10 M2: 300ms 이하, 외부 호출 제외).

개발 DB(M1 수집 데이터)를 읽고, 카카오 호출은 fixture 재생으로 대체한다. 쿼터 증가(DB 쓰기)는
실제와 같게 호출마다 수행하되 provider 이름을 `bench`로 따로 두고 끝나면 지운다.
실행: backend/에서 `python -m scripts.bench_route_search [반복 수]`
"""
import asyncio
import json
import statistics
import sys
import time
import uuid
from datetime import UTC, datetime
from pathlib import Path

import httpx
from sqlalchemy import text

from app.adapters.base import Route
from app.adapters.kakao import parse_directions
from app.core.config import get_settings
from app.core.db import make_engine, make_session_factory
from app.core.quota import PgQuota
from app.domain.repo import PgStationRepo
from app.main import create_app

FIXTURES = Path(__file__).parents[1] / "tests" / "fixtures"
ROUTES = ["kakao_directions_urban.json", "kakao_directions_base.json", "kakao_directions_expressway.json"]


class ReplayRouter:
    def __init__(self, quota: PgQuota):
        self.quota = quota
        self.routes = {n: parse_directions(json.loads((FIXTURES / n).read_text(encoding="utf-8")))
                       for n in ROUTES}
        self.current = ROUTES[0]

    async def route(self, origin, destination, priority, via=None):
        await self.quota.acquire("bench")
        base = self.routes[self.current]
        if via is None:
            return base
        return Route(base.distance_m + 500, base.duration_s + 60, [])


def p95(xs: list[float]) -> float:
    return statistics.quantiles(xs, n=100, method="inclusive")[94]


async def main(n: int) -> None:
    engine = make_engine()
    sessions = make_session_factory(engine)
    router = ReplayRouter(PgQuota(sessions, {"bench": 10**9}))
    app = create_app(get_settings().model_copy(update={"run_scheduler": False}), sessions=sessions,
                     repo=PgStationRepo(sessions), route_provider=router, place_provider=None,
                     clock=lambda: datetime.now(UTC))
    timings: dict[str, list[float]] = {"route-search": [], "nearby": []}
    async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://t") as c:
        for i in range(n + 10):  # 앞 10회는 워밍업
            name = ROUTES[i % len(ROUTES)]
            router.current = name
            r = router.routes[name]
            o, d = r.roads[0].coords[0], r.roads[-1].coords[-1]
            body = {"origin": {"lat": o[1], "lng": o[0]}, "destination": {"lat": d[1], "lng": d[0]},
                    "fuel": "gasoline" if i % 2 else "diesel"}
            h = {"X-Install-Id": str(uuid.uuid4())}
            t0 = time.perf_counter()
            resp = await c.post("/v1/route-search", json=body, headers=h)
            t1 = time.perf_counter()
            assert resp.status_code == 200, resp.text
            near = await c.get("/v1/nearby", headers=h, params={
                "lat": o[1], "lng": o[0], "radius_m": (1000, 3000, 5000)[i % 3], "fuel": "gasoline"})
            t2 = time.perf_counter()
            assert near.status_code == 200, near.text
            if i >= 10:
                timings["route-search"].append((t1 - t0) * 1000)
                timings["nearby"].append((t2 - t1) * 1000)
    async with sessions() as s, s.begin():
        await s.execute(text("DELETE FROM api_quota WHERE provider = 'bench'"))
        n_st = (await s.execute(text("SELECT count(*) FROM stations"))).scalar()
    await engine.dispose()
    print(f"stations={n_st} requests={n} each")
    for k, xs in timings.items():
        print(f"{k}: p50={statistics.median(xs):.1f}ms p95={p95(xs):.1f}ms max={max(xs):.1f}ms")


if __name__ == "__main__":
    asyncio.run(main(int(sys.argv[1]) if len(sys.argv) > 1 else 300))
