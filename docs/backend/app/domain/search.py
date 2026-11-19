"""경로 검색 엔진 (SPEC 6.2)과 주변 모드 (SPEC 6.4)."""
import asyncio
import logging
import math
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Protocol

from app.adapters.base import LatLng, Route, RouteError, RouteProvider
from app.core.constants import (
    CORRIDOR_M,
    ESTIMATE_FACTOR,
    HIGHWAY_CORRIDOR_M,
    HIGHWAY_NAME_KEYWORDS,
    HIGHWAY_ROAD_NAMES,
    MAX_DETOUR_M,
    MAX_DETOUR_S,
    MAX_VERIFY_CALLS,
    NEARBY_ROUND_TRIP,
    NEARBY_WINDING_FACTOR,
    PRICE_STALE_HOURS,
    RESULT_LIMIT,
    START_SKIP_M,
    VERIFY_TOP_N,
)
from app.core.quota import QuotaExceeded
from app.domain.saving import (
    detour_cost,
    fill_liters,
    gross_saving,
    median_price,
    round_half_up,
)

log = logging.getLogger(__name__)

Coords = list[tuple[float, float]]  # [(lon, lat), ...]


@dataclass(frozen=True)
class StationRow:
    station_id: str
    name: str
    brand: str
    lat: float
    lng: float
    price: int
    price_updated_at: datetime
    is_self: bool | None
    has_carwash: bool | None
    is_kpetro: bool | None
    dist_m: float  # 경로까지 수직거리(perp_m) 또는 현위치 직선거리


@dataclass(frozen=True)
class CorridorQuery:
    line: Coords  # 전체 경로
    general: list[Coords]  # 일반 구간 도로들
    highway: list[Coords]  # 고속도로 구간 도로들
    fuel: str
    fresh_after: datetime
    corridor_m: float = CORRIDOR_M
    highway_corridor_m: float = HIGHWAY_CORRIDOR_M
    start_skip_m: float = START_SKIP_M


class StationRepo(Protocol):
    async def corridor(self, q: CorridorQuery) -> list[StationRow]:
        """회랑 필터(SPEC 6.2 3단계). START_SKIP 이내와 신선하지 않은 가격은 제외한다."""

    async def nearby(
        self, center: LatLng, radius_m: int, fuel: str, fresh_after: datetime
    ) -> list[StationRow]: ...


@dataclass(frozen=True)
class SearchParams:
    fuel: str
    liters: float
    kmpl: float
    amount_krw: int | None = None


@dataclass
class Candidate:
    row: StationRow
    detour_m: float
    detour_s: int | None
    verified: bool = False
    score: float = 0.0  # 내부 기준가로 계산한 순이득(정렬용)
    gross_saving: int | None = None
    net_saving: int | None = None


@dataclass(frozen=True)
class SearchResult:
    route: Route | None
    baseline_price: int | None
    degraded: str | None
    candidates: list[Candidate]


def is_highway(road_name: str) -> bool:
    return any(k in road_name for k in HIGHWAY_NAME_KEYWORDS + HIGHWAY_ROAD_NAMES)


def split_route(route: Route) -> tuple[Coords, list[Coords], list[Coords]]:
    """전체 좌표열과 일반/고속도로 구간 도로 좌표열."""
    line: Coords = []
    general: list[Coords] = []
    highway: list[Coords] = []
    for road in route.roads:
        if len(road.coords) < 2:
            continue
        line.extend(road.coords if not line or line[-1] != road.coords[0] else road.coords[1:])
        (highway if is_highway(road.name) else general).append(road.coords)
    return line, general, highway


def fresh_after(now: datetime) -> datetime:
    return now - timedelta(hours=PRICE_STALE_HOURS)


def _price_rank(cands: list[Candidate], params: SearchParams) -> int | None:
    """후보가 3개 이상이면 노출용 기준가를 정하고, 정렬 점수와 절약액을 채운다.

    후보가 3개 미만이어도 정렬은 해야 하므로 내부 중앙값으로 점수를 계산한다. 기준가를 무엇으로 두든
    리터 기준 순위는 같고(기준가 항이 모든 후보에 같게 더해짐), 노출하지 않으므로 사용자에게 보이지 않는다.
    """
    if not cands:
        return None
    internal = median_price([c.row.price for c in cands])
    shown = internal if len(cands) >= 3 else None
    for c in cands:
        _score(c, internal, params)
        if shown is None:
            c.gross_saving = c.net_saving = None
    return shown


def _score(c: Candidate, baseline: int, params: SearchParams) -> None:
    price = c.row.price
    liters = fill_liters(price, params.liters, params.amount_krw)
    gross = gross_saving(baseline, price, liters)
    net = gross - detour_cost(c.detour_m, params.kmpl, price)
    c.score = net
    c.gross_saving = round_half_up(gross)
    c.net_saving = round_half_up(net)


def _order(c: Candidate) -> tuple[int, float, str]:
    """순이득(반올림한 원 단위) 내림차순, 동률이면 우회 거리 오름차순(SPEC 6.2 7단계, 6.3 round)."""
    return (-round_half_up(c.score), c.detour_m, c.row.station_id)


def _over_limit(detour_m: float, detour_s: int) -> bool:
    return detour_m > MAX_DETOUR_M or detour_s > MAX_DETOUR_S


async def route_search(
    origin: LatLng,
    destination: LatLng,
    priority: str,
    params: SearchParams,
    repo: StationRepo,
    router: RouteProvider,
    now: datetime,
) -> SearchResult:
    # 1. 기본 경로
    base: Route | None
    try:
        base = await router.route(origin, destination, priority)
        line, general, highway = split_route(base)
        if len(line) < 2:
            raise RouteError("좌표 부족")
    except (RouteError, QuotaExceeded) as e:
        log.warning("기본 경로 실패, 직선 폴백: %s", type(e).__name__)
        base = None
        line = [(origin.lng, origin.lat), (destination.lng, destination.lat)]
        general, highway = [line], []

    # 2~3. 고속도로 판정과 회랑 필터
    rows = await repo.corridor(CorridorQuery(line, general, highway, params.fuel, fresh_after(now)))

    # 4~5. 기준가, 추정 우회로 사전 정렬
    cands = [Candidate(r, r.dist_m * ESTIMATE_FACTOR, None) for r in rows]
    baseline = _price_rank(cands, params)
    cands.sort(key=_order)

    if base is None:  # 8. 폴백: 3~5단계만
        return SearchResult(None, baseline, "no_route", cands[:RESULT_LIMIT])

    # 6. 실측 검증
    degraded = None
    internal = median_price([c.row.price for c in cands]) if cands else 0
    dropped: set[int] = set()
    calls = 0
    nxt = 0
    batch_size = min(VERIFY_TOP_N, MAX_VERIFY_CALLS)
    for round_no in range(2):  # 상한 초과 탈락분은 한 번만 보충한다
        batch = list(range(nxt, min(nxt + batch_size, len(cands))))
        nxt += len(batch)
        calls += len(batch)
        if not batch:
            break
        results = await asyncio.gather(
            *(router.route(origin, destination, priority, via=LatLng(cands[i].row.lat, cands[i].row.lng))
              for i in batch),
            return_exceptions=True,
        )
        n_dropped = 0
        for i, res in zip(batch, results, strict=True):
            if isinstance(res, BaseException):
                if not isinstance(res, (RouteError, QuotaExceeded)):
                    raise res
                degraded = "estimated_detour"  # 이 후보는 추정값으로 남긴다
                continue
            dm = max(0, res.distance_m - base.distance_m)
            ds = max(0, res.duration_s - base.duration_s)
            if _over_limit(dm, ds):
                dropped.add(i)
                n_dropped += 1
                continue
            c = cands[i]
            c.detour_m, c.detour_s, c.verified = dm, ds, True
            _score(c, internal, params)
        if round_no == 0:
            batch_size = min(n_dropped, MAX_VERIFY_CALLS - calls)

    # 7. 최종 정렬: 검증 후보(실측) 다음 미검증 후보(추정)
    kept = [c for i, c in enumerate(cands) if i not in dropped]
    if baseline is None:
        for c in kept:
            c.gross_saving = c.net_saving = None
    verified = sorted((c for c in kept if c.verified), key=_order)
    unverified = [c for c in kept if not c.verified]  # 이미 추정 순서
    return SearchResult(base, baseline, degraded, (verified + unverified)[:RESULT_LIMIT])


async def nearby_search(
    center: LatLng, radius_m: int, params: SearchParams, repo: StationRepo, now: datetime
) -> SearchResult:
    rows = await repo.nearby(center, radius_m, params.fuel, fresh_after(now))
    cands = [Candidate(r, r.dist_m * NEARBY_ROUND_TRIP * NEARBY_WINDING_FACTOR, None) for r in rows]
    baseline = _price_rank(cands, params)
    cands.sort(key=_order)
    return SearchResult(None, baseline, None, cands[:RESULT_LIMIT])


def detour_m_out(c: Candidate) -> int:
    return int(math.floor(c.detour_m + 0.5))
