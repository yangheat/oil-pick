"""오피넷 일반 API 어댑터. 필드는 tests/fixtures/opinet_*.json 실응답 기준."""
import logging
from datetime import datetime, timedelta, timezone

import httpx

from app.adapters.base import AroundItem, DetailPrice, FetchError, StationDetail
from app.core.constants import (
    FETCH_RETRIES,
    OPINET_AROUND_RADIUS_M,
    OPINET_PRODCD,
    OPINET_PRODCD_REV,
)
from app.core.coords import katec_to_wgs84
from app.core.quota import QuotaStore

log = logging.getLogger(__name__)
logging.getLogger("httpx").setLevel(logging.WARNING)  # 요청 URL에 API 키가 들어 있어 기록하지 않는다
BASE_URL = "https://www.opinet.co.kr/api"
KST = timezone(timedelta(hours=9))


class OpinetPriceSource:
    def __init__(self, api_key: str, quota: QuotaStore, client: httpx.AsyncClient | None = None):
        self._key = api_key
        self._quota = quota
        self._client = client or httpx.AsyncClient(timeout=10)

    async def _get(self, endpoint: str, params: dict) -> dict:
        """쿼터 확보 -> 호출. 실패 시 FETCH_RETRIES회 재시도(시도마다 쿼터 1회).

        QuotaExceeded는 그대로 올린다. 키가 로그에 남지 않도록 URL은 기록하지 않는다.
        """
        last: Exception | None = None
        for attempt in range(1 + FETCH_RETRIES):
            await self._quota.acquire("opinet")
            try:
                r = await self._client.get(
                    f"{BASE_URL}/{endpoint}",
                    params={"code": self._key, "out": "json", **params},
                )
                r.raise_for_status()
                body = r.json()
                if "RESULT" not in body or "OIL" not in body["RESULT"]:
                    raise ValueError("RESULT.OIL 없음")
                return body["RESULT"]
            except (httpx.HTTPError, ValueError) as e:
                last = e
                if isinstance(e, httpx.HTTPStatusError) and e.response.status_code < 500:
                    log.warning("opinet %s 4xx, 재시도 안 함", endpoint)
                    break
                log.warning("opinet %s 실패(%d/%d): %s", endpoint, attempt + 1,
                            1 + FETCH_RETRIES, type(e).__name__)
        raise FetchError(f"{endpoint} 실패") from last

    async def around(self, katec_x: float, katec_y: float, fuel: str) -> list[AroundItem]:
        res = await self._get(
            "aroundAll.do",
            {"x": katec_x, "y": katec_y, "radius": OPINET_AROUND_RADIUS_M,
             "prodcd": OPINET_PRODCD[fuel], "sort": 1},
        )
        return _parse(parse_around, res, "aroundAll.do")

    async def detail(self, station_id: str) -> StationDetail:
        res = await self._get("detailById.do", {"id": station_id})
        return _parse(parse_detail, res, "detailById.do")


def _parse(fn, result: dict, endpoint: str):
    try:
        return fn(result)
    except (KeyError, IndexError, TypeError, ValueError) as e:
        raise FetchError(f"{endpoint} 응답 형식 오류: {type(e).__name__}") from e


def parse_around(result: dict) -> list[AroundItem]:
    items = []
    for o in result["OIL"]:
        lon, lat = katec_to_wgs84(o["GIS_X_COOR"], o["GIS_Y_COOR"])
        items.append(AroundItem(
            station_id=o["UNI_ID"], name=o["OS_NM"], brand=o["POLL_DIV_CD"],
            lon=lon, lat=lat, price=int(o["PRICE"]),
        ))
    return items


def parse_detail(result: dict) -> StationDetail:
    o = result["OIL"][0]
    prices = []
    for p in o.get("OIL_PRICE", []):
        fuel = OPINET_PRODCD_REV.get(p["PRODCD"])
        if fuel is None:
            continue  # 등유 등 앱 대상 아님
        prices.append(DetailPrice(fuel, int(p["PRICE"]), _trade_time(p)))
    return StationDetail(
        station_id=o["UNI_ID"],
        address=o.get("NEW_ADR") or o.get("VAN_ADR") or None,
        has_carwash=o.get("CAR_WASH_YN") == "Y",
        is_kpetro=o.get("KPETRO_YN") == "Y",
        prices=prices,
    )


def _trade_time(p: dict) -> datetime | None:
    try:
        return datetime.strptime(p["TRADE_DT"] + p["TRADE_TM"], "%Y%m%d%H%M%S").replace(tzinfo=KST)
    except (KeyError, ValueError):
        return None
