"""주유소 조회 SQL (PostGIS). 거리 연산은 EPSG:5179로 한다(SPEC 5.1)."""
from dataclasses import dataclass
from datetime import datetime

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.adapters.base import LatLng
from app.domain.search import Coords, CorridorQuery, StationRow


def _linestring(c: Coords) -> str:
    return "(" + ",".join(f"{x!r} {y!r}" for x, y in c) + ")"


def line_wkt(c: Coords) -> str:
    return "LINESTRING" + _linestring(c)


def multiline_wkt(lines: list[Coords]) -> str | None:
    lines = [ln for ln in lines if len(ln) >= 2]
    if not lines:
        return None
    return "MULTILINESTRING(" + ",".join(_linestring(ln) for ln in lines) + ")"


_SELECT = """
  s.id, s.name, s.brand, s.lat, s.lon, p.price, p.fetched_at, s.is_self, s.has_carwash, s.is_kpetro
"""

_CORRIDOR = text(
    f"""
    WITH r AS (
      SELECT ST_Transform(ST_GeomFromText(:line, 4326), 5179) AS line,
             ST_Transform(ST_GeomFromText(:gen, 4326), 5179) AS gen,
             ST_Transform(ST_GeomFromText(:hwy, 4326), 5179) AS hwy
    ), c AS (
      SELECT {_SELECT},
             ST_LineLocatePoint(r.line, s.geom) * ST_Length(r.line) AS progress_m,
             ST_Distance(r.line, s.geom) AS perp_m
      FROM r
      JOIN stations s
        ON (r.gen IS NOT NULL AND ST_DWithin(s.geom, r.gen, :corr))
        OR (r.hwy IS NOT NULL AND ST_DWithin(s.geom, r.hwy, :hcorr))
      JOIN prices p ON p.station_id = s.id AND p.fuel = :fuel AND p.fetched_at >= :fresh
    )
    SELECT * FROM c WHERE progress_m >= :skip
    """
)

_NEARBY = text(
    f"""
    WITH o AS (SELECT ST_Transform(ST_SetSRID(ST_MakePoint(:lng, :lat), 4326), 5179) AS pt)
    SELECT {_SELECT}, ST_Distance(o.pt, s.geom) AS dist_m
    FROM o
    JOIN stations s ON ST_DWithin(s.geom, o.pt, :radius)
    JOIN prices p ON p.station_id = s.id AND p.fuel = :fuel AND p.fetched_at >= :fresh
    """
)


def _row(r, dist: float) -> StationRow:
    return StationRow(
        station_id=r.id, name=r.name, brand=r.brand, lat=r.lat, lng=r.lon,
        price=r.price, price_updated_at=r.fetched_at,
        is_self=r.is_self, has_carwash=r.has_carwash, is_kpetro=r.is_kpetro, dist_m=dist,
    )


@dataclass(frozen=True)
class FuelPrice:
    fuel: str
    price: int
    updated_at: datetime


@dataclass(frozen=True)
class StationInfo:
    station_id: str
    name: str
    brand: str
    address: str | None
    lat: float
    lng: float
    is_self: bool | None
    has_carwash: bool | None
    is_kpetro: bool | None
    prices: list[FuelPrice]


class PgStationRepo:
    def __init__(self, sessions: async_sessionmaker[AsyncSession]):
        self._sessions = sessions

    async def corridor(self, q: CorridorQuery) -> list[StationRow]:
        params = {
            "line": line_wkt(q.line), "gen": multiline_wkt(q.general), "hwy": multiline_wkt(q.highway),
            "corr": q.corridor_m, "hcorr": q.highway_corridor_m, "skip": q.start_skip_m,
            "fuel": q.fuel, "fresh": q.fresh_after,
        }
        async with self._sessions() as s:
            rows = (await s.execute(_CORRIDOR, params)).all()
        return [_row(r, r.perp_m) for r in rows]

    async def nearby(
        self, center: LatLng, radius_m: int, fuel: str, fresh_after: datetime
    ) -> list[StationRow]:
        params = {"lng": center.lng, "lat": center.lat, "radius": radius_m,
                  "fuel": fuel, "fresh": fresh_after}
        async with self._sessions() as s:
            rows = (await s.execute(_NEARBY, params)).all()
        return [_row(r, r.dist_m) for r in rows]

    async def station(self, station_id: str) -> StationInfo | None:
        async with self._sessions() as s:
            st = (
                await s.execute(
                    text("SELECT id, name, brand, address, lat, lon, is_self, has_carwash, is_kpetro "
                         "FROM stations WHERE id = :id"),
                    {"id": station_id},
                )
            ).first()
            if st is None:
                return None
            prices = (
                await s.execute(
                    text("SELECT fuel, price, fetched_at FROM prices WHERE station_id = :id ORDER BY fuel"),
                    {"id": station_id},
                )
            ).all()
        return StationInfo(
            station_id=st.id, name=st.name, brand=st.brand, address=st.address, lat=st.lat, lng=st.lon,
            is_self=st.is_self, has_carwash=st.has_carwash, is_kpetro=st.is_kpetro,
            prices=[FuelPrice(p.fuel, p.price, p.fetched_at) for p in prices],
        )
