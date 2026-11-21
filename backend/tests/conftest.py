import json
from pathlib import Path

import pytest

FIXTURES = Path(__file__).parent / "fixtures"


@pytest.fixture
def fx():
    def load(name: str):
        return json.loads((FIXTURES / name).read_text(encoding="utf-8"))

    return load


class CountingQuota:
    """단위 테스트용 인메모리 쿼터."""

    def __init__(self, limit: int):
        self.limit = limit
        self.count = 0

    async def acquire(self, provider: str) -> None:
        from app.core.quota import QuotaExceeded

        if self.count >= self.limit:
            raise QuotaExceeded(provider)
        self.count += 1
