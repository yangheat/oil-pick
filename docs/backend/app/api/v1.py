"""엔드포인트 (SPEC 7). 사용자 위치·경로·검색어는 저장하지 않고 로그에도 남기지 않는다."""
import json
from datetime import UTC, datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Header, Query, Request
from fastapi.responses import JSONResponse
from sqlalchemy import text

from app.adapters.base import LatLng, PlaceSearchError
from app.api.errors import ApiError
from app.api.schemas import (
    CandidateOut,
    ConfigOut,
    EventIn,
    FuelPriceOut,
    PlaceOut,
    RouteOut,
    RouteSearchRequest,
    SearchResponse,
    StationOut,
)
from app.core.constants import (
    DEFAULT_KMPL,
    DEFAULT_LITERS,
    EVENT_NAMES,
    NEARBY_RADII_M,
    PLACES_LIMIT,
    SOURCE_NOTICE,
)
from app.core.quota import QuotaExceeded, kst_today
from app.domain.search import (
    SearchParams,
    SearchResult,
    detour_m_out,
    nearby_search,
    route_search,
)

KST = timezone(timedelta(hours=9))
MAX_EVENT_BYTES = 2048
# 좌표·검색어로 쓰일 수 있는 키. 이벤트 props에 있으면 400(SPEC 7).
FORBIDDEN_PROP_KEYS = {
    "lat", "lng", "lon", "long", "latitude", "longitude", "x", "y", "coord", "coords",
    "coordinate", "coordinates", "location", "position", "origin", "destination", "via",
    "q", "query", "keyword", "search", "search_term", "address",
}


async def install_id(request: Request, x_install_id: str | None = Header(default=None)) -> str:
    if not x_install_id or len(x_install_id) > 64:
        raise ApiError(400, "missing_install_id", "X-Install-Id 헤더가 필요합니다")
    if not request.app.state.limiter.allow(x_install_id):
        raise ApiError(429, "rate_limited", "요청이 너무 많습니다. 잠시 후 다시 시도하세요")
    return x_install_id


router = APIRouter(prefix="/v1", dependencies=[Depends(install_id)])
health_router = APIRouter()


def _now(request: Request) -> datetime:
    return request.app.state.clock()


def _response(res: SearchResult) -> SearchResponse:
    return SearchResponse(
        route=(RouteOut(distance_m=res.route.distance_m, duration_s=res.route.duration_s)
               if res.route else None),
        baseline_price=res.baseline_price,
        degraded=res.degraded,
        candidates=[
            CandidateOut(
                station_id=c.row.station_id, name=c.row.name, brand=c.row.brand,
                lat=c.row.lat, lng=c.row.lng, price=c.row.price,
                price_updated_at=c.row.price_updated_at.astimezone(KST),
                detour_m=detour_m_out(c), detour_s=c.detour_s, detour_verified=c.verified,
                gross_saving=c.gross_saving, net_saving=c.net_saving,
                is_self=c.row.is_self, has_carwash=c.row.has_carwash, is_kpetro=c.row.is_kpetro,
            )
            for c in res.candidates
        ],
        source_notice=SOURCE_NOTICE,
    )


@router.post("/route-search", response_model=SearchResponse)
async def post_route_search(body: RouteSearchRequest, request: Request) -> SearchResponse:
    st = request.app.state
    params = SearchParams(body.fuel, body.liters_or_default, body.kmpl, body.amount_krw)
    res = await route_search(
        LatLng(body.origin.lat, body.origin.lng),
        LatLng(body.destination.lat, body.destination.lng),
        body.priority, params, st.repo, st.router, _now(request),
    )
    return _response(res)


@router.get("/nearby", response_model=SearchResponse)
async def get_nearby(
    request: Request,
    lat: float = Query(ge=-90, le=90),
    lng: float = Query(ge=-180, le=180),
    radius_m: int = Query(),
    fuel: str = Query(pattern="^(gasoline|diesel|premium|lpg)$"),
    liters: float | None = Query(default=None, gt=0, le=200),
    amount_krw: int | None = Query(default=None, gt=0, le=1_000_000),
    kmpl: float | None = Query(default=None, gt=0, le=100),
) -> SearchResponse:
    if radius_m not in NEARBY_RADII_M:
        raise ApiError(400, "invalid_request", f"radius_m은 {NEARBY_RADII_M} 중 하나")
    if liters is not None and amount_krw is not None:
        raise ApiError(400, "invalid_request", "liters와 amount_krw 중 하나만 보낸다")
    params = SearchParams(fuel, liters if liters is not None else DEFAULT_LITERS,
                          kmpl if kmpl is not None else DEFAULT_KMPL, amount_krw)
    res = await nearby_search(LatLng(lat, lng), radius_m, params, request.app.state.repo, _now(request))
    return _response(res)


@router.get("/stations/{station_id}", response_model=StationOut)
async def get_station(station_id: str, request: Request) -> StationOut:
    info = await request.app.state.repo.station(station_id)
    if info is None:
        raise ApiError(404, "not_found", "주유소를 찾을 수 없습니다")
    return StationOut(
        station_id=info.station_id, name=info.name, brand=info.brand, address=info.address,
        lat=info.lat, lng=info.lng, is_self=info.is_self, has_carwash=info.has_carwash,
        is_kpetro=info.is_kpetro,
        prices=[FuelPriceOut(fuel=p.fuel, price=p.price, updated_at=p.updated_at.astimezone(KST))
                for p in info.prices],
        source_notice=SOURCE_NOTICE,
    )


@router.get("/places", response_model=list[PlaceOut])
async def get_places(
    request: Request,
    q: str = Query(min_length=1, max_length=100),
    lat: float | None = Query(default=None, ge=-90, le=90),
    lng: float | None = Query(default=None, ge=-180, le=180),
) -> list[PlaceOut]:
    near = LatLng(lat, lng) if lat is not None and lng is not None else None
    try:
        places = await request.app.state.places.search(q.strip(), near, PLACES_LIMIT)
    except (PlaceSearchError, QuotaExceeded) as e:
        raise ApiError(503, "place_search_unavailable", "장소 검색을 잠시 사용할 수 없습니다") from e
    return [PlaceOut(name=p.name, address=p.address, lat=p.lat, lng=p.lng) for p in places[:PLACES_LIMIT]]


@router.get("/config", response_model=ConfigOut)
async def get_config(request: Request) -> ConfigOut:
    s = request.app.state.settings
    return ConfigOut(ads_enabled=s.ads_enabled, purchase_enabled=s.purchase_enabled)


def has_forbidden_key(value) -> bool:
    if isinstance(value, dict):
        return any(str(k).lower() in FORBIDDEN_PROP_KEYS or has_forbidden_key(v) for k, v in value.items())
    if isinstance(value, list):
        return any(has_forbidden_key(v) for v in value)
    return False


@router.post("/events", status_code=204)
async def post_event(body: EventIn, request: Request, iid: str = Depends(install_id)) -> None:
    if body.name not in EVENT_NAMES:
        raise ApiError(400, "invalid_event", "허용되지 않은 이벤트 이름")
    if has_forbidden_key(body.props):
        raise ApiError(400, "forbidden_props", "좌표·검색어는 보낼 수 없습니다")
    raw = json.dumps(body.props, ensure_ascii=False)
    if len(raw.encode("utf-8")) > MAX_EVENT_BYTES:
        raise ApiError(400, "invalid_request", "props가 너무 큽니다")
    async with request.app.state.sessions() as s, s.begin():
        await s.execute(
            text("INSERT INTO events (install_id, name, props, created_at) "
                 "VALUES (:iid, :name, CAST(:props AS jsonb), :at)"),
            {"iid": iid, "name": body.name, "props": raw, "at": datetime.now(UTC)},
        )


@health_router.get("/healthz")
async def healthz(request: Request):
    try:
        async with request.app.state.sessions() as s:
            last = (await s.execute(text("SELECT max(updated_at) FROM stations"))).scalar()
            quota = (
                await s.execute(
                    text("SELECT provider, count FROM api_quota WHERE day = :d ORDER BY provider"),
                    {"d": kst_today()},
                )
            ).all()
    except Exception as e:  # noqa: BLE001 - DB 상태만 알린다
        return JSONResponse(status_code=503, content={"db": "error", "error": type(e).__name__})
    return {
        "db": "ok",
        "last_collected_at": last.astimezone(KST).isoformat() if last else None,
        "quota_today": {p: c for p, c in quota},
    }
