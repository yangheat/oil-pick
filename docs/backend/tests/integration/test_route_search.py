"""route-search 통합 시나리오 (SPEC 9): PostGIS에 fixture 주유소 50곳을 넣고 검증한다.

기대 후보 집합은 구현의 SQL과 별개로, pyproj로 EPSG:5179에 투영한 뒤 파이썬으로 점-선분 거리와
경로상 진행 거리를 계산해 만든다.
"""
import json
import math
from datetime import UTC, datetime, timedelta

import httpx
import pytest
from pyproj import Transformer
from sqlalchemy import text

from app.adapters.base import LatLng, Route, RouteError
from app.adapters.kakao import KakaoRouteProvider, parse_directions
from app.core.config import Settings
from app.core.quota import PgQuota
from app.domain.repo import PgStationRepo
from app.domain.saving import median_price
from app.domain.search import CorridorQuery, split_route
from app.main import create_app
from tests.conftest import FIXTURES

pytestmark = pytest.mark.integration

NOW = datetime(2026, 11, 20, 3, 0, tzinfo=UTC)
H = {"X-Install-Id": "it"}
_to5179 = Transformer.from_crs("EPSG:4326", "EPSG:5179", always_xy=True)
_to4326 = Transformer.from_crs("EPSG:5179", "EPSG:4326", always_xy=True)
STATIONS = json.loads((FIXTURES / "stations_50.json").read_text(encoding="utf-8"))["stations"]
VIA_DETOUR = (400, 50)


def _route(name: str) -> Route:
    return parse_directions(json.loads((FIXTURES / name).read_text(encoding="utf-8")))


def _endpoints(route: Route) -> tuple[LatLng, LatLng]:
    a, b = route.roads[0].coords[0], route.roads[-1].coords[-1]
    return LatLng(a[1], a[0]), LatLng(b[1], b[0])


# --- 독립 기하 계산(파이썬) ---
def _xy(lon, lat):
    return _to5179.transform(lon, lat)


def _poly(coords):
    return [_xy(x, y) for x, y in coords]


def _dist_along(p, poly) -> tuple[float, float]:
    """점 p에서 폴리라인까지 최단거리와, 그 최근접점까지의 경로상 거리."""
    best, along, acc = math.inf, 0.0, 0.0
    for (x1, y1), (x2, y2) in zip(poly, poly[1:], strict=False):
        dx, dy = x2 - x1, y2 - y1
        seg = math.hypot(dx, dy)
        t = 0.0 if seg == 0 else max(0.0, min(1.0, ((p[0] - x1) * dx + (p[1] - y1) * dy) / seg**2))
        d = math.hypot(p[0] - (x1 + t * dx), p[1] - (y1 + t * dy))
        if d < best:
            best, along = d, acc + t * seg
        acc += seg
    return best, along


def expected_ids(route: Route, stations, fresh: set[str]) -> set[str]:
    line, general, highway = split_route(route)
    full = _poly(line)
    out = set()
    for s in stations:
        if s["id"] not in fresh:
            continue
        p = _xy(s["lon"], s["lat"])
        d_gen = min((_dist_along(p, _poly(g))[0] for g in general), default=math.inf)
        d_hwy = min((_dist_along(p, _poly(h))[0] for h in highway), default=math.inf)
        _, along = _dist_along(p, full)
        if (d_gen <= 800 or d_hwy <= 150) and along >= 300:
            out.add(s["id"])
    return out


def offset(coords, i: int, dist_m: float) -> tuple[float, float]:
    """coords[i]에서 진행 방향의 왼쪽 수직으로 dist_m 떨어진 점(lon, lat)."""
    (x1, y1), (x2, y2) = _xy(*coords[i]), _xy(*coords[i + 1])
    n = math.hypot(x2 - x1, y2 - y1)
    return _to4326.transform(x1 - (y2 - y1) / n * dist_m, y1 + (x2 - x1) / n * dist_m)


def synth(sid, lon, lat, prices):
    return {"id": sid, "name": f"합성{sid}", "brand": "ETC", "address": None, "lon": lon, "lat": lat,
            "has_carwash": None, "is_kpetro": None, "prices": prices}


async def load(sessions, stations, fetched: dict[str, datetime] | None = None):
    fetched = fetched or {}
    async with sessions() as s, s.begin():
        for x in stations:
            await s.execute(
                text("INSERT INTO stations (id, name, brand, address, lon, lat, geom, has_carwash, "
                     "is_kpetro, updated_at) VALUES (:id, :name, :brand, :address, :lon, :lat, "
                     "ST_Transform(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326), 5179), :cw, :kp, :now)"),
                {"id": x["id"], "name": x["name"], "brand": x["brand"], "address": x["address"],
                 "lon": x["lon"], "lat": x["lat"], "cw": x["has_carwash"], "kp": x["is_kpetro"],
                 "now": NOW - timedelta(hours=1)},
            )
            for fuel, price in x["prices"].items():
                await s.execute(text("INSERT INTO prices VALUES (:i, :f, :p, :t)"),
                                {"i": x["id"], "f": fuel, "p": price,
                                 "t": fetched.get(x["id"], NOW - timedelta(hours=1))})


class FixtureRouter:
    """기본 경로는 fixture 재생, 경유 경로는 기본 + 고정 우회량(카카오 호출 없음)."""

    def __init__(self, route: Route, fail_base=False, fail_via=False):
        self.base, self.fail_base, self.fail_via = route, fail_base, fail_via
        self.via_calls = 0

    async def route(self, origin, destination, priority, via=None):
        if via is None:
            if self.fail_base:
                raise RouteError("x")
            return self.base
        self.via_calls += 1
        if self.fail_via:
            raise RouteError("x")
        return Route(self.base.distance_m + VIA_DETOUR[0], self.base.duration_s + VIA_DETOUR[1], [])


def _client(sessions, router):
    app = create_app(Settings(_env_file=None, run_scheduler=False), sessions=sessions,
                     repo=PgStationRepo(sessions), route_provider=router, place_provider=None,
                     clock=lambda: NOW)
    return httpx.AsyncClient(transport=httpx.ASGITransport(app=app), base_url="http://t")


def _body(route: Route, fuel: str) -> dict:
    o, d = _endpoints(route)
    return {"origin": {"lat": o.lat, "lng": o.lng}, "destination": {"lat": d.lat, "lng": d.lng},
            "fuel": fuel, "liters": 40, "kmpl": 12.0}


def _prices(ids, fuel, stations):
    return [s["prices"][fuel] for s in stations if s["id"] in ids]


async def _repo_ids(sessions, route, fuel):
    line, gen, hwy = split_route(route)
    rows = await PgStationRepo(sessions).corridor(
        CorridorQuery(line, gen, hwy, fuel, NOW - timedelta(hours=36)))
    return {r.station_id for r in rows}


async def test_scenario_urban(sessions):
    """도심: 회랑 800m, START_SKIP, 신선도, 기준가, 실측 검증 상위 3개."""
    route = _route("kakao_directions_urban.json")
    line, _, _ = split_route(route)
    # 출발 직후(경로상 약 100m)의 아주 싼 합성 주유소는 제외되어야 한다.
    full = _poly(line)
    acc, i_skip = 0.0, 0
    while acc < 100:
        acc += math.dist(full[i_skip], full[i_skip + 1])
        i_skip += 1
    skip = synth("SKIP", *line[i_skip], {"gasoline": 1500})
    stations = STATIONS + [skip]
    stale = {"A0000908": NOW - timedelta(hours=37), "A0009705": NOW - timedelta(hours=35)}
    await load(sessions, stations, stale)
    fresh = {s["id"] for s in stations if "gasoline" in s["prices"]} - {"A0000908"}

    expected = expected_ids(route, stations, fresh)
    assert "SKIP" not in expected and "A0000908" not in expected and "A0009705" in expected
    assert len(expected) >= 10
    assert await _repo_ids(sessions, route, "gasoline") == expected

    router = FixtureRouter(route)
    async with _client(sessions, router) as c:
        r = await c.post("/v1/route-search", json=_body(route, "gasoline"), headers=H)
    assert r.status_code == 200
    j = r.json()
    baseline = median_price(_prices(expected, "gasoline", stations))
    assert j["baseline_price"] == baseline and j["degraded"] is None
    assert j["route"] == {"distance_m": route.distance_m, "duration_s": route.duration_s}
    cands = j["candidates"]
    assert len(cands) == 10 and {c["station_id"] for c in cands} <= expected
    assert router.via_calls == 3
    assert [c["detour_verified"] for c in cands] == [True] * 3 + [False] * 7
    top = cands[:3]
    assert [c["net_saving"] for c in top] == sorted((c["net_saving"] for c in top), reverse=True)
    for c in top:
        assert (c["detour_m"], c["detour_s"]) == VIA_DETOUR
        assert c["gross_saving"] == (baseline - c["price"]) * 40
        assert c["net_saving"] == round((baseline - c["price"]) * 40 - 0.4 / 12 * c["price"])


async def test_scenario_highway(sessions):
    """고속도로 포함: 고속도로 구간은 150m, 일반 구간은 800m."""
    route = _route("kakao_directions_base.json")
    # 일반 도로에서 먼 마지막 경부고속도로 구간(양재 이남, 약 6.1km)의 가운데
    hwy_road = [rd for rd in route.roads if rd.name == "경부고속도로"][-1]
    gen_road = next(rd for rd in route.roads if rd.name == "광교로")
    mid_h, mid_g = len(hwy_road.coords) // 2, len(gen_road.coords) // 2
    extra = [
        synth("H_IN", *offset(hwy_road.coords, mid_h, 100), {"gasoline": 1700}),
        synth("H_OUT", *offset(hwy_road.coords, mid_h, 400), {"gasoline": 1700}),
        synth("G_IN", *offset(gen_road.coords, mid_g, 400), {"gasoline": 1700}),
        synth("G_OUT", *offset(gen_road.coords, mid_g, 900), {"gasoline": 1700}),
    ]
    stations = STATIONS + extra
    await load(sessions, stations)
    fresh = {s["id"] for s in stations if "gasoline" in s["prices"]}
    expected = expected_ids(route, stations, fresh)
    assert {"H_IN", "G_IN"} <= expected and not {"H_OUT", "G_OUT"} & expected
    assert await _repo_ids(sessions, route, "gasoline") == expected

    async with _client(sessions, FixtureRouter(route)) as c:
        r = await c.post("/v1/route-search", json=_body(route, "gasoline"), headers=H)
    j = r.json()
    ids = {c["station_id"] for c in j["candidates"]}
    assert ids == expected if len(expected) <= 10 else ids <= expected
    assert j["baseline_price"] == median_price(_prices(expected, "gasoline", stations))


async def test_scenario_fewer_than_three(sessions):
    """후보 3개 미만: 기준가와 절약액을 내지 않는다(고속도로 경로, 고급휘발유는 1곳)."""
    route = _route("kakao_directions_base.json")
    await load(sessions, STATIONS)
    fresh = {s["id"] for s in STATIONS if "premium" in s["prices"]}
    expected = expected_ids(route, STATIONS, fresh)
    assert 0 < len(expected) < 3
    async with _client(sessions, FixtureRouter(route)) as c:
        r = await c.post("/v1/route-search", json=_body(route, "premium"), headers=H)
    j = r.json()
    assert j["baseline_price"] is None
    assert {c["station_id"] for c in j["candidates"]} == expected
    assert all(c["gross_saving"] is None and c["net_saving"] is None for c in j["candidates"])


async def test_fallback_no_route_straight_line(sessions):
    route = _route("kakao_directions_urban.json")
    await load(sessions, STATIONS)
    router = FixtureRouter(route, fail_base=True)
    async with _client(sessions, router) as c:
        r = await c.post("/v1/route-search", json=_body(route, "gasoline"), headers=H)
    j = r.json()
    assert j["degraded"] == "no_route" and j["route"] is None and router.via_calls == 0
    o, d = _endpoints(route)
    straight = Route(0, 0, [type(route.roads[0])("직선", [(o.lng, o.lat), (d.lng, d.lat)])])
    fresh = {s["id"] for s in STATIONS if "gasoline" in s["prices"]}
    expected = expected_ids(straight, STATIONS, fresh)
    assert j["candidates"] and {c["station_id"] for c in j["candidates"]} <= expected
    assert all(not c["detour_verified"] and c["detour_s"] is None for c in j["candidates"])


async def test_fallback_estimated_detour(sessions):
    route = _route("kakao_directions_urban.json")
    await load(sessions, STATIONS)
    router = FixtureRouter(route, fail_via=True)
    async with _client(sessions, router) as c:
        r = await c.post("/v1/route-search", json=_body(route, "gasoline"), headers=H)
    j = r.json()
    assert j["degraded"] == "estimated_detour" and j["route"]["distance_m"] == route.distance_m
    assert router.via_calls == 3
    line = _poly(split_route(route)[0])
    by_id = {s["id"]: s for s in STATIONS}
    for c in j["candidates"]:
        assert not c["detour_verified"]
        perp, _ = _dist_along(_xy(by_id[c["station_id"]]["lon"], by_id[c["station_id"]]["lat"]), line)
        assert abs(c["detour_m"] - perp * 2.4) <= 2


async def test_kakao_quota_exhausted_falls_back_without_calls(sessions):
    """카카오 쿼터 차단이면 외부 호출 없이 직선 폴백(SPEC 2 비용 원칙)."""
    route = _route("kakao_directions_urban.json")
    await load(sessions, STATIONS)
    calls = []
    transport = httpx.MockTransport(lambda r: calls.append(r) or httpx.Response(500))
    client = httpx.AsyncClient(transport=transport)
    router = KakaoRouteProvider("KEY", PgQuota(sessions, {"kakao_directions": 0}), client)
    async with _client(sessions, router) as c:
        r = await c.post("/v1/route-search", json=_body(route, "gasoline"), headers=H)
    assert r.json()["degraded"] == "no_route" and calls == []


async def test_nearby_and_station_detail(sessions):
    await load(sessions, STATIONS, {"A0000908": NOW - timedelta(hours=40)})
    s0 = next(s for s in STATIONS if s["id"] == "A0000908")
    async with _client(sessions, FixtureRouter(_route("kakao_directions_urban.json"))) as c:
        r = await c.get("/v1/nearby", params={"lat": s0["lat"], "lng": s0["lon"],
                                             "radius_m": 1000, "fuel": "gasoline"}, headers=H)
        d = await c.get("/v1/stations/A0000908", headers=H)
    j = r.json()
    p0 = _xy(s0["lon"], s0["lat"])
    expected = {s["id"] for s in STATIONS if "gasoline" in s["prices"] and s["id"] != "A0000908"
                and math.dist(p0, _xy(s["lon"], s["lat"])) <= 1000}
    assert {c["station_id"] for c in j["candidates"]} == expected
    dj = d.json()
    assert dj["station_id"] == "A0000908" and {p["fuel"] for p in dj["prices"]} == set(s0["prices"])


async def test_events_and_healthz(sessions):
    await load(sessions, STATIONS[:1])
    async with _client(sessions, FixtureRouter(_route("kakao_directions_urban.json"))) as c:
        ok = await c.post("/v1/events", json={"name": "navi_launched", "props": {"navi": "kakao"}}, headers=H)
        h = await c.get("/healthz")
    assert ok.status_code == 204
    async with sessions() as s:
        row = (await s.execute(text("SELECT install_id, name, props FROM events"))).one()
    assert tuple(row) == ("it", "navi_launched", {"navi": "kakao"})
    assert h.status_code == 200
    hj = h.json()
    assert hj["db"] == "ok" and hj["last_collected_at"].startswith("2026-11-20T11:00")


async def test_urban_expressway_uses_highway_corridor(sessions):
    """강변북로(도시고속도로) 구간은 150m 회랑: 경로에서 133~751m 떨어진 주유소 중 150m 넘는 곳은 빠진다."""
    route = _route("kakao_directions_expressway.json")
    await load(sessions, STATIONS)
    fresh = {s["id"] for s in STATIONS if "gasoline" in s["prices"]}
    expected = expected_ids(route, STATIONS, fresh)
    got = await _repo_ids(sessions, route, "gasoline")
    assert got == expected
    assert not {"A0000228", "A0000238", "A0009392"} & got  # 강변북로에서 590m 이상
