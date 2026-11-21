"""요청·응답 스키마 (SPEC 7). 좌표는 WGS84 {lat, lng}."""
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.core.constants import DEFAULT_KMPL, DEFAULT_LITERS

Fuel = Literal["gasoline", "diesel", "premium", "lpg"]


class Point(BaseModel):
    lat: float = Field(ge=-90, le=90)
    lng: float = Field(ge=-180, le=180)


class RouteSearchRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    origin: Point
    destination: Point
    fuel: Fuel
    liters: float | None = Field(default=None, gt=0, le=200)
    amount_krw: int | None = Field(default=None, gt=0, le=1_000_000)  # 금액 기준(SPEC 6.3)
    kmpl: float = Field(default=DEFAULT_KMPL, gt=0, le=100)
    priority: Literal["recommend", "distance"] = "recommend"

    @model_validator(mode="after")
    def _one_amount(self):
        if self.liters is not None and self.amount_krw is not None:
            raise ValueError("liters와 amount_krw 중 하나만 보낸다")
        return self

    @property
    def liters_or_default(self) -> float:
        return self.liters if self.liters is not None else DEFAULT_LITERS


class RouteOut(BaseModel):
    distance_m: int
    duration_s: int


class CandidateOut(BaseModel):
    station_id: str
    name: str
    brand: str
    lat: float
    lng: float
    price: int
    price_updated_at: datetime
    detour_m: int
    detour_s: int | None
    detour_verified: bool
    gross_saving: int | None
    net_saving: int | None
    is_self: bool | None
    has_carwash: bool | None
    is_kpetro: bool | None


class SearchResponse(BaseModel):
    route: RouteOut | None
    baseline_price: int | None
    degraded: Literal["no_route", "estimated_detour"] | None
    candidates: list[CandidateOut]
    source_notice: str


class FuelPriceOut(BaseModel):
    fuel: str
    price: int
    updated_at: datetime


class StationOut(BaseModel):
    station_id: str
    name: str
    brand: str
    address: str | None
    lat: float
    lng: float
    is_self: bool | None
    has_carwash: bool | None
    is_kpetro: bool | None
    prices: list[FuelPriceOut]
    source_notice: str


class PlaceOut(BaseModel):
    name: str
    address: str
    lat: float
    lng: float


class ConfigOut(BaseModel):
    ads_enabled: bool
    purchase_enabled: bool


class EventIn(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str
    props: dict = Field(default_factory=dict)
