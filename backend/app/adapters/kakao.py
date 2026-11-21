"""카카오 어댑터: 자동차 길찾기(RouteProvider), 키워드 장소 검색(PlaceSearchProvider).

요청 규격: 카카오모빌리티 https://developers.kakaomobility.com/guide/navi-api/directions.html,
카카오 로컬 https://developers.kakao.com/docs/ko/local/dev-guide (2026-11-19 확인).
응답 필드: tests/fixtures/kakao_*.json 실응답 기준.
요청 URL에 사용자 좌표·검색어가 들어가므로 URL과 예외 메시지를 로그에 남기지 않는다.
응답은 저장·캐싱하지 않는다(SPEC 4).
"""
import logging

import httpx

from app.adapters.base import (
    LatLng,
    Place,
    PlaceSearchError,
    Road,
    Route,
    RouteError,
)
from app.core.quota import QuotaStore

log = logging.getLogger(__name__)
logging.getLogger("httpx").setLevel(logging.WARNING)

DIRECTIONS_URL = "https://apis-navi.kakaomobility.com/v1/directions"
KEYWORD_URL = "https://dapi.kakao.com/v2/local/search/keyword.json"
PRIORITY = {"recommend": "RECOMMEND", "distance": "DISTANCE"}
TIMEOUT_S = 5.0


def _xy(p: LatLng) -> str:
    return f"{p.lng},{p.lat}"


class KakaoRouteProvider:
    def __init__(self, api_key: str, quota: QuotaStore, client: httpx.AsyncClient | None = None):
        self._key = api_key
        self._quota = quota
        self._client = client or httpx.AsyncClient(timeout=TIMEOUT_S)

    async def route(
        self, origin: LatLng, destination: LatLng, priority: str, via: LatLng | None = None
    ) -> Route:
        params = {"origin": _xy(origin), "destination": _xy(destination), "priority": PRIORITY[priority]}
        if via is not None:
            params["waypoints"] = _xy(via)
        await self._quota.acquire("kakao_directions")  # QuotaExceeded는 그대로 올린다
        try:
            r = await self._client.get(
                DIRECTIONS_URL, params=params, headers={"Authorization": f"KakaoAK {self._key}"}
            )
            r.raise_for_status()
            body = r.json()
        except (httpx.HTTPError, ValueError) as e:
            status = e.response.status_code if isinstance(e, httpx.HTTPStatusError) else None
            log.warning("kakao directions 실패: %s %s", type(e).__name__, status)
            raise RouteError(type(e).__name__) from None
        return parse_directions(body)


def parse_directions(body: dict) -> Route:
    try:
        r = body["routes"][0]
        code = r["result_code"]
        if code != 0:
            log.info("kakao directions result_code=%s", code)
            raise RouteError(f"result_code={code}")
        roads = []
        for section in r["sections"]:
            for road in section["roads"]:
                v = road["vertexes"]
                roads.append(Road(road["name"], [(v[i], v[i + 1]) for i in range(0, len(v) - 1, 2)]))
        return Route(int(r["summary"]["distance"]), int(r["summary"]["duration"]), roads)
    except (KeyError, IndexError, TypeError, ValueError) as e:
        raise RouteError(f"응답 형식 오류: {type(e).__name__}") from None


class KakaoPlaceSearch:
    def __init__(self, api_key: str, quota: QuotaStore, client: httpx.AsyncClient | None = None):
        self._key = api_key
        self._quota = quota
        self._client = client or httpx.AsyncClient(timeout=TIMEOUT_S)

    async def search(self, query: str, near: LatLng | None, limit: int) -> list[Place]:
        params: dict = {"query": query, "size": limit}
        if near is not None:
            params |= {"x": str(near.lng), "y": str(near.lat)}
        await self._quota.acquire("kakao_local")
        try:
            r = await self._client.get(
                KEYWORD_URL, params=params, headers={"Authorization": f"KakaoAK {self._key}"}
            )
            r.raise_for_status()
            return parse_places(r.json())[:limit]
        except (httpx.HTTPError, ValueError, KeyError, TypeError) as e:
            status = e.response.status_code if isinstance(e, httpx.HTTPStatusError) else None
            log.warning("kakao local 실패: %s %s", type(e).__name__, status)
            raise PlaceSearchError(type(e).__name__) from None


def parse_places(body: dict) -> list[Place]:
    return [
        Place(
            name=d["place_name"],
            address=d.get("road_address_name") or d.get("address_name") or "",
            lat=float(d["y"]),
            lng=float(d["x"]),
        )
        for d in body["documents"]
    ]
