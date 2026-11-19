"""외부 호출 인터페이스 (SPEC 4): PriceSource, RouteProvider, PlaceSearchProvider."""
from dataclasses import dataclass
from datetime import datetime
from typing import Protocol


@dataclass(frozen=True)
class AroundItem:
    station_id: str
    name: str
    brand: str
    lon: float
    lat: float
    price: int


@dataclass(frozen=True)
class DetailPrice:
    fuel: str
    price: int
    updated_at: datetime | None


@dataclass(frozen=True)
class StationDetail:
    station_id: str
    address: str | None
    has_carwash: bool
    is_kpetro: bool
    prices: list[DetailPrice]


class FetchError(Exception):
    """재시도 후에도 응답을 얻지 못함."""


class PriceSource(Protocol):
    async def around(self, katec_x: float, katec_y: float, fuel: str) -> list[AroundItem]: ...

    async def detail(self, station_id: str) -> StationDetail: ...


# --- 경로 (SPEC 6.2) ---
@dataclass(frozen=True)
class LatLng:
    lat: float
    lng: float


@dataclass(frozen=True)
class Road:
    name: str
    coords: list[tuple[float, float]]  # [(lon, lat), ...] WGS84


@dataclass(frozen=True)
class Route:
    distance_m: int
    duration_s: int
    roads: list[Road]


class RouteError(Exception):
    """경로를 얻지 못함(HTTP 오류, 시간 초과, result_code != 0)."""


class RouteProvider(Protocol):
    async def route(
        self, origin: LatLng, destination: LatLng, priority: str, via: LatLng | None = None
    ) -> Route:
        """priority: recommend | distance. 쿼터 차단이면 QuotaExceeded, 그 밖의 실패는 RouteError."""


# --- 장소 검색 (SPEC 7 /v1/places) ---
@dataclass(frozen=True)
class Place:
    name: str
    address: str
    lat: float
    lng: float


class PlaceSearchError(Exception):
    """장소 검색 실패."""


class PlaceSearchProvider(Protocol):
    async def search(self, query: str, near: LatLng | None, limit: int) -> list[Place]: ...
