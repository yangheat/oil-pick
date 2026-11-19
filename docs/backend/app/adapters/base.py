"""외부 호출 인터페이스 (SPEC 4). M1에서는 PriceSource만 구현한다."""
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
