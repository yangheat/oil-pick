"""카카오 어댑터: fixture 재생."""
import logging

import httpx
import pytest

from app.adapters.base import LatLng, PlaceSearchError, RouteError
from app.adapters.kakao import KakaoPlaceSearch, KakaoRouteProvider, parse_directions, parse_places
from app.core.quota import QuotaExceeded
from app.domain.search import is_highway, split_route
from tests.conftest import FIXTURES, CountingQuota

ORIGIN = LatLng(37.498, 127.027)
DEST = LatLng(37.263, 127.028)


def _client(handler):
    return httpx.AsyncClient(transport=httpx.MockTransport(handler))


def _text(name):
    return (FIXTURES / name).read_text(encoding="utf-8")


def test_parse_base_route(fx):
    r = parse_directions(fx("kakao_directions_base.json"))
    assert (r.distance_m, r.duration_s) == (32436, 2520)
    assert len(r.roads) == 23
    assert r.roads[0].name == "서초대로"
    assert r.roads[0].coords[0] == pytest.approx((127.02704792, 37.49793645))


def test_parse_waypoint_route_concatenates_sections(fx):
    r = parse_directions(fx("kakao_directions_waypoint.json"))
    assert (r.distance_m, r.duration_s) == (43150, 4618)
    assert len(r.roads) == 11 + 19


def test_result_code_nonzero_is_route_error(fx):
    with pytest.raises(RouteError):
        parse_directions(fx("kakao_directions_same_point.json"))  # result_code 104


def test_highway_by_road_name(fx):
    roads = parse_directions(fx("kakao_directions_base.json")).roads
    names = {rd.name for rd in roads if is_highway(rd.name)}
    assert names == {"경부고속도로", "용인서울고속도로"}
    _, general, highway = split_route(parse_directions(fx("kakao_directions_base.json")))
    assert len(highway) == 15 and len(general) == 8


def test_urban_expressway_is_highway(fx):
    # 강변북로는 이름에 "고속도로"가 없지만 도시고속도로 목록으로 고속도로 구간이 된다(DECISIONS 2026-11-20).
    r = parse_directions(fx("kakao_directions_expressway.json"))
    assert {rd.name for rd in r.roads if is_highway(rd.name)} == {"강변북로"}
    assert not is_highway("여의대방로") and not is_highway("우면산로") and not is_highway("양재대로")


async def test_route_request_params_and_quota():
    seen = []

    def handler(req: httpx.Request):
        seen.append(req)
        via = "waypoints" in req.url.params
        name = "kakao_directions_waypoint.json" if via else "kakao_directions_base.json"
        return httpx.Response(200, text=_text(name))

    q = CountingQuota(10)
    p = KakaoRouteProvider("KEY", q, _client(handler))
    base = await p.route(ORIGIN, DEST, "recommend")
    via = await p.route(ORIGIN, DEST, "distance", via=LatLng(37.41, 127.03))
    assert base.distance_m == 32436 and via.distance_m == 43150
    a, b = seen
    assert a.url.host == "apis-navi.kakaomobility.com" and a.url.path == "/v1/directions"
    assert a.url.params["origin"] == "127.027,37.498" and a.url.params["destination"] == "127.028,37.263"
    assert a.url.params["priority"] == "RECOMMEND" and "waypoints" not in a.url.params
    assert b.url.params["priority"] == "DISTANCE" and b.url.params["waypoints"] == "127.03,37.41"
    assert a.headers["Authorization"] == "KakaoAK KEY"
    assert q.count == 2


async def test_route_quota_exceeded_makes_no_call():
    calls = []
    p = KakaoRouteProvider("KEY", CountingQuota(0), _client(lambda r: calls.append(r) or httpx.Response(200)))
    with pytest.raises(QuotaExceeded):
        await p.route(ORIGIN, DEST, "recommend")
    assert calls == []


async def test_route_http_error_is_route_error_and_not_logged_with_coords(caplog):
    caplog.set_level(logging.DEBUG)
    p = KakaoRouteProvider("KEY", CountingQuota(5), _client(lambda r: httpx.Response(500)))
    with pytest.raises(RouteError):
        await p.route(ORIGIN, DEST, "recommend")
    assert "37.498" not in caplog.text and "KEY" not in caplog.text


async def test_route_timeout_is_route_error():
    def handler(req):
        raise httpx.ReadTimeout("t", request=req)

    with pytest.raises(RouteError):
        await KakaoRouteProvider("KEY", CountingQuota(5), _client(handler)).route(ORIGIN, DEST, "recommend")


def test_parse_places(fx):
    ps = parse_places(fx("kakao_local_keyword.json"))
    assert len(ps) == 5
    assert ps[0].name == "강남역 2호선"
    assert ps[0].address == "서울 강남구 강남대로 지하 396"  # 도로명 우선
    assert ps[0].lat == pytest.approx(37.49808633653005) and ps[0].lng == pytest.approx(127.02800140627488)
    assert ps[3].address == "서울 강남구 역삼동"  # 도로명이 비면 지번


async def test_place_request_params():
    seen = []

    def handler(req):
        seen.append(req)
        return httpx.Response(200, text=_text("kakao_local_keyword.json"))

    q = CountingQuota(5)
    ps = await KakaoPlaceSearch("KEY", q, _client(handler)).search("강남역", LatLng(37.5, 127.0), 10)
    assert len(ps) == 5 and q.count == 1
    u = seen[0].url
    assert (u.host, u.path) == ("dapi.kakao.com", "/v2/local/search/keyword.json")
    assert u.params["query"] == "강남역" and u.params["size"] == "10"
    assert u.params["x"] == "127.0" and u.params["y"] == "37.5"


async def test_place_errors():
    with pytest.raises(PlaceSearchError):
        await KakaoPlaceSearch("KEY", CountingQuota(5), _client(lambda r: httpx.Response(400))).search(
            "a", None, 10)
    with pytest.raises(QuotaExceeded):
        await KakaoPlaceSearch("KEY", CountingQuota(0), _client(lambda r: httpx.Response(200))).search(
            "a", None, 10)
