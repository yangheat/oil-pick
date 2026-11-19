"""general 수집기 (SPEC 5.2)."""
import asyncio
import json
import logging
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta
from pathlib import Path

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.adapters.base import FetchError, PriceSource
from app.core.constants import (
    DETAIL_REFRESH_DAYS,
    GENERAL_FUELS,
    MAX_GRID_CALLS,
)
from app.core.quota import QuotaExceeded

log = logging.getLogger(__name__)
GRID_PATH = Path(__file__).with_name("pilot_region.json")
AROUND_LIMIT = 50  # 오피넷 반경 검색 응답 상한. 도달하면 누락 가능성을 경고한다.


def load_grid(path: Path = GRID_PATH) -> list[tuple[float, float]]:
    pts = json.loads(path.read_text(encoding="utf-8"))["points"]
    return [(p["x"], p["y"]) for p in pts]


def validate_grid(grid: list, fuels=GENERAL_FUELS) -> None:
    """격자 수 x 유종 수가 한도를 넘으면 기동을 실패시킨다."""
    if len(grid) * len(fuels) > MAX_GRID_CALLS:
        raise RuntimeError(
            f"격자 {len(grid)}점 x 유종 {len(fuels)} = {len(grid) * len(fuels)}회 > {MAX_GRID_CALLS}"
        )


@dataclass
class CollectReport:
    stations_upserted: int = 0
    prices_upserted: int = 0
    details_fetched: int = 0
    failures: list[str] = field(default_factory=list)
    quota_stopped: bool = False


_UPSERT_STATION = text(
    """
    INSERT INTO stations (id, name, brand, lon, lat, geom, updated_at)
    VALUES (:id, :name, :brand, :lon, :lat,
            ST_Transform(ST_SetSRID(ST_MakePoint(:lon, :lat), 4326), 5179), :now)
    ON CONFLICT (id) DO UPDATE SET name = excluded.name, brand = excluded.brand,
      lon = excluded.lon, lat = excluded.lat, geom = excluded.geom, updated_at = excluded.updated_at
    """
)
_UPSERT_PRICE = text(
    """
    INSERT INTO prices (station_id, fuel, price, fetched_at) VALUES (:sid, :fuel, :price, :at)
    ON CONFLICT (station_id, fuel) DO UPDATE SET price = excluded.price, fetched_at = excluded.fetched_at
    WHERE excluded.fetched_at >= prices.fetched_at
    """
)
_UPDATE_DETAIL = text(
    """
    UPDATE stations SET address = :address, has_carwash = :carwash, is_kpetro = :kpetro,
      detail_fetched_at = :now WHERE id = :id
    """
)
_STALE_DETAIL = text(
    """
    SELECT id FROM stations
    WHERE detail_fetched_at IS NULL OR detail_fetched_at < :cutoff
    ORDER BY detail_fetched_at ASC NULLS FIRST, id
    """
)


async def collect_general(
    source: PriceSource,
    sessions: async_sessionmaker[AsyncSession],
    grid: list[tuple[float, float]],
    now: datetime | None = None,
) -> CollectReport:
    validate_grid(grid)
    now = now or datetime.now(UTC)
    report = CollectReport()
    try:
        await _collect_grid(source, sessions, grid, now, report)
        await _collect_details(source, sessions, now, report)
    except QuotaExceeded as e:
        report.quota_stopped = True
        log.warning("쿼터 차단으로 수집 중단: %s", e.provider)
    if report.failures:
        log.warning("수집 실패 목록: %s", report.failures)
    log.info("수집 완료: %s", report)
    return report


async def _collect_grid(source, sessions, grid, now, report: CollectReport) -> None:
    for fuel in GENERAL_FUELS:
        for x, y in grid:
            try:
                items = await source.around(x, y, fuel)
            except FetchError:
                report.failures.append(f"around {fuel} ({x},{y})")
                continue
            if len(items) >= AROUND_LIMIT:
                log.warning("반경 검색 결과가 상한(%d)에 도달: %s (%s,%s)", AROUND_LIMIT, fuel, x, y)
            async with sessions() as s, s.begin():
                for it in items:
                    await s.execute(_UPSERT_STATION, {
                        "id": it.station_id, "name": it.name, "brand": it.brand,
                        "lon": it.lon, "lat": it.lat, "now": now})
                    await s.execute(_UPSERT_PRICE, {
                        "sid": it.station_id, "fuel": fuel, "price": it.price, "at": now})
            report.stations_upserted += len(items)
            report.prices_upserted += len(items)


async def _collect_details(source, sessions, now, report: CollectReport) -> None:
    cutoff = now - timedelta(days=DETAIL_REFRESH_DAYS)
    async with sessions() as s:
        ids = [r[0] for r in (await s.execute(_STALE_DETAIL, {"cutoff": cutoff})).all()]
    for sid in ids:
        try:
            d = await source.detail(sid)
        except FetchError:
            report.failures.append(f"detail {sid}")
            # 계속 실패하는 주유소가 대기열 앞을 막지 않도록 시도 시각을 남긴다(다음 시도는 30일 뒤).
            async with sessions() as s, s.begin():
                await s.execute(text("UPDATE stations SET detail_fetched_at = :now WHERE id = :id"),
                                {"now": now, "id": sid})
            continue
        async with sessions() as s, s.begin():
            await s.execute(_UPDATE_DETAIL, {
                "id": sid, "address": d.address, "carwash": d.has_carwash,
                "kpetro": d.is_kpetro, "now": now})
            for p in d.prices:
                await s.execute(_UPSERT_PRICE, {
                    "sid": sid, "fuel": p.fuel, "price": p.price, "at": p.updated_at or now})
        report.details_fetched += 1


async def _main() -> None:
    from app.adapters.opinet import OpinetPriceSource
    from app.core.config import get_settings
    from app.core.db import make_engine, make_session_factory
    from app.core.quota import PgQuota

    logging.basicConfig(level=logging.INFO)
    st = get_settings()
    engine = make_engine()
    sessions = make_session_factory(engine)
    source = OpinetPriceSource(st.opinet_api_key, PgQuota(sessions))
    print(await collect_general(source, sessions, load_grid()))
    await engine.dispose()


if __name__ == "__main__":
    asyncio.run(_main())
