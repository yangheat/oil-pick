"""API 계층 (SPEC 7): 가짜 저장소·제공자로 형식, 오류, 호출 제한을 검증한다."""
import logging
from datetime import UTC, datetime, timedelta

import httpx
import pytest

from app.adapters.base import Place, PlaceSearchError, Road, Route
from app.api.ratelimit import RateLimiter
from app.core.config import Settings
from app.core.quota import QuotaExceeded
from app.domain.repo import FuelPrice, StationInfo
from app.domain.search import StationRow
from app.main import StripQueryFilter, create_app

NOW = datetime(2026, 11, 20, 3, 0, tzinfo=UTC)
H = {"X-Install-Id": "test-install"}
BODY = {"origin": {"lat": 37.498, "lng": 127.027}, "destination": {"lat": 37.263, "lng": 127.028},
        "fuel": "gasoline", "liters": 40, "kmpl": 12.0, "priority": "recommend"}


def _row(sid, price, perp):
    return StationRow(sid, "OO주유소", "SKE", 37.41 + perp / 1e5, 127.03, price,
                      datetime(2026, 11, 19, 21, 31, tzinfo=UTC), None, True, False, perp)


class Repo:
    def __init__(self, rows=None):
        self.rows = rows if rows is not None else [_row("A1", 1615, 100), _row("A2", 1680, 50),
                                                    _row("A3", 1700, 20)]

    async def corridor(self, q):
        return self.rows

    async def nearby(self, center, radius_m, fuel, fresh_after):
        return self.rows

    async def station(self, sid):
        if sid != "A1":
            return None
        return StationInfo("A1", "OO주유소", "SKE", "서울 어딘가", 37.41, 127.03, None, True, False,
                           [FuelPrice("diesel", 1500, NOW - timedelta(hours=40)),
                            FuelPrice("gasoline", 1615, NOW)])


class Router:
    async def route(self, origin, destination, priority, via=None):
        if via is None:
            return Route(31250, 2710, [Road("강남대로", [(127.027, 37.498), (127.028, 37.263)])])
        return Route(31250 + 350, 2710 + 60, [])


class Places:
    def __init__(self, result):
        self.result = result
        self.args = None

    async def search(self, q, near, limit):
        self.args = (q, near, limit)
        if isinstance(self.result, Exception):
            raise self.result
        return self.result


def _app(**kw):
    defaults = dict(sessions=None, repo=Repo(), route_provider=Router(),
                    place_provider=Places([Place("강남역", "서울 강남구", 37.49, 127.02)]), clock=lambda: NOW)
    defaults.update(kw)
    settings = defaults.pop("settings", Settings(_env_file=None, ads_enabled=True, purchase_enabled=False))
    return create_app(settings, **defaults)


@pytest.fixture
def client():
    def make(**kw):
        return httpx.AsyncClient(transport=httpx.ASGITransport(app=_app(**kw)), base_url="http://t")

    return make


async def test_route_search_response_shape(client):
    async with client() as c:
        r = await c.post("/v1/route-search", json=BODY, headers=H)
    assert r.status_code == 200
    j = r.json()
    assert set(j) == {"route", "baseline_price", "degraded", "candidates", "source_notice"}
    assert j["route"] == {"distance_m": 31250, "duration_s": 2710}
    assert j["baseline_price"] == 1680 and j["degraded"] is None
    assert j["source_notice"] == "유가정보 출처: 한국석유공사 오피넷"
    c0 = j["candidates"][0]
    assert set(c0) == {"station_id", "name", "brand", "lat", "lng", "price", "price_updated_at", "detour_m",
                       "detour_s", "detour_verified", "gross_saving", "net_saving", "is_self", "has_carwash",
                       "is_kpetro"}
    # SPEC 7 예시와 같은 값: 1,615원, +350m/60s, gross 2,600, net 2,553
    assert (c0["station_id"], c0["price"], c0["detour_m"], c0["detour_s"]) == ("A1", 1615, 350, 60)
    assert (c0["gross_saving"], c0["net_saving"], c0["detour_verified"]) == (2600, 2553, True)
    assert c0["price_updated_at"] == "2026-11-20T06:31:00+09:00"


async def test_route_search_defaults_when_amount_omitted(client):
    body = {k: v for k, v in BODY.items() if k not in ("liters", "kmpl", "priority")}
    async with client() as c:
        r = await c.post("/v1/route-search", json=body, headers=H)
    assert r.status_code == 200 and r.json()["candidates"][0]["gross_saving"] == 2600  # 기본 40L


async def test_validation_error_format_does_not_echo_input(client):
    bad = {**BODY, "origin": {"lat": 137.123456, "lng": 127.027}}
    async with client() as c:
        r = await c.post("/v1/route-search", json=bad, headers=H)
        r2 = await c.post("/v1/route-search", json={**BODY, "liters": 40, "amount_krw": 50000}, headers=H)
    assert r.status_code == 400 and r.json()["code"] == "invalid_request"
    assert "137.123456" not in r.text
    assert r2.status_code == 400


async def test_missing_install_id(client):
    async with client() as c:
        r = await c.get("/v1/config")
    assert r.status_code == 400 and r.json() == {"code": "missing_install_id",
                                                 "message": "X-Install-Id 헤더가 필요합니다"}


async def test_rate_limit_20_per_minute(client):
    async with client() as c:
        codes = [(await c.get("/v1/config", headers=H)).status_code for _ in range(21)]
        other = await c.get("/v1/config", headers={"X-Install-Id": "other"})
    assert codes[:20] == [200] * 20 and codes[20] == 429
    assert other.status_code == 200


def test_rate_limiter_window():
    t = [0.0]
    rl = RateLimiter(limit=2, clock=lambda: t[0])
    assert rl.allow("a") and rl.allow("a") and not rl.allow("a")
    t[0] = 59.9
    assert not rl.allow("a")
    t[0] = 60.0
    assert rl.allow("a")


async def test_config_flags(client):
    async with client() as c:
        r = await c.get("/v1/config", headers=H)
    assert r.json() == {"ads_enabled": True, "purchase_enabled": False}


async def test_nearby(client):
    async with client() as c:
        q = {"lat": 37.5, "lng": 127.0, "radius_m": 3000, "fuel": "diesel"}
        ok = await c.get("/v1/nearby", params=q, headers=H)
        bad = await c.get("/v1/nearby", params={**q, "radius_m": 2000}, headers=H)
    assert ok.status_code == 200
    j = ok.json()
    assert j["route"] is None and j["baseline_price"] == 1680
    assert all(c["detour_verified"] is False and c["detour_s"] is None for c in j["candidates"])
    assert bad.status_code == 400 and bad.json()["code"] == "invalid_request"


async def test_station_detail(client):
    async with client() as c:
        r = await c.get("/v1/stations/A1", headers=H)
        missing = await c.get("/v1/stations/NOPE", headers=H)
    assert r.status_code == 200
    j = r.json()
    assert [p["fuel"] for p in j["prices"]] == ["diesel", "gasoline"]
    assert j["prices"][1]["updated_at"] == "2026-11-20T12:00:00+09:00"
    assert missing.status_code == 404 and missing.json()["code"] == "not_found"


async def test_places(client):
    places = Places([Place(f"p{i}", "a", 37.0, 127.0) for i in range(15)])
    async with client(place_provider=places) as c:
        r = await c.get("/v1/places", params={"q": " 강남역 ", "lat": 37.5, "lng": 127.0}, headers=H)
    assert r.status_code == 200 and len(r.json()) == 10
    assert set(r.json()[0]) == {"name", "address", "lat", "lng"}
    assert places.args[0] == "강남역" and places.args[2] == 10


@pytest.mark.parametrize("err", [PlaceSearchError("x"), QuotaExceeded("kakao_local")])
async def test_places_unavailable(client, err):
    async with client(place_provider=Places(err)) as c:
        r = await c.get("/v1/places", params={"q": "강남역"}, headers=H)
    assert r.status_code == 503 and r.json()["code"] == "place_search_unavailable"


@pytest.mark.parametrize("props", [
    {"lat": 37.5}, {"screen": "result", "Lng": 127.0}, {"q": "강남역"}, {"nested": {"query": "집"}},
    {"items": [{"destination": "회사"}]},
])
async def test_events_reject_coords_and_queries(client, props):
    async with client() as c:
        r = await c.post("/v1/events", json={"name": "search_done", "props": props}, headers=H)
    assert r.status_code == 400 and r.json()["code"] == "forbidden_props"


async def test_events_reject_unknown_name(client):
    async with client() as c:
        r = await c.post("/v1/events", json={"name": "page_view", "props": {}}, headers=H)
    assert r.status_code == 400 and r.json()["code"] == "invalid_event"


def test_access_log_filter_strips_query():
    rec = logging.LogRecord("uvicorn.access", logging.INFO, "", 0, '%s - "%s %s HTTP/%s" %d',
                            ("1.2.3.4:5", "GET", "/v1/places?q=%EC%A7%91&lat=37.5", "1.1", 200), None)
    StripQueryFilter().filter(rec)
    msg = rec.getMessage()
    assert "q=" not in msg and "37.5" not in msg and "1.2.3.4" not in msg and "/v1/places" in msg


async def test_events_count_once_toward_rate_limit(client):
    async with client() as c:
        codes = [(await c.post("/v1/events", json={"name": "x"}, headers=H)).status_code for _ in range(20)]
        last = await c.post("/v1/events", json={"name": "x"}, headers=H)
    assert set(codes) == {400} and last.status_code == 429
