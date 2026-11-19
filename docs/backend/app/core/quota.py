"""외부 API 일일 쿼터 (SPEC 4). 호출 직전에 원자적으로 증가시킨다."""
from datetime import UTC, date, datetime, timedelta
from typing import Protocol

from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker

from app.core.constants import KST_OFFSET_HOURS, QUOTA_LIMITS


class QuotaExceeded(Exception):
    def __init__(self, provider: str):
        super().__init__(f"일일 쿼터 차단 기준 초과: {provider}")
        self.provider = provider


def kst_today(now: datetime | None = None) -> date:
    now = now or datetime.now(UTC)
    return (now + timedelta(hours=KST_OFFSET_HOURS)).date()


class QuotaStore(Protocol):
    async def acquire(self, provider: str) -> None:
        """호출 1회분을 확보한다. 차단 기준이면 QuotaExceeded."""


class PgQuota:
    _SQL = text(
        """
        INSERT INTO api_quota (provider, day, count) VALUES (:p, :d, 1)
        ON CONFLICT (provider, day) DO UPDATE SET count = api_quota.count + 1
        WHERE api_quota.count < :limit
        RETURNING count
        """
    )

    def __init__(self, sessions: async_sessionmaker[AsyncSession], limits: dict[str, int] | None = None):
        self._sessions = sessions
        self._limits = limits or QUOTA_LIMITS

    async def acquire(self, provider: str) -> None:
        limit = self._limits[provider]
        async with self._sessions() as s, s.begin():
            if limit <= 0:
                raise QuotaExceeded(provider)
            row = (
                await s.execute(self._SQL, {"p": provider, "d": kst_today(), "limit": limit})
            ).first()
        if row is None:
            raise QuotaExceeded(provider)
