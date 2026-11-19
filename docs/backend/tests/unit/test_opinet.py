import json
from datetime import UTC, datetime

import httpx
import pytest

from app.adapters.base import FetchError
from app.adapters.opinet import OpinetPriceSource
from app.core.quota import QuotaExceeded, kst_today
from tests.conftest import FIXTURES, CountingQuota


def _source(handler, limit=100):
    quota = CountingQuota(limit)
    client = httpx.AsyncClient(transport=httpx.MockTransport(handler))
    return OpinetPriceSource("KEY", quota, client), quota


def _file(name):
    return (FIXTURES / name).read_text(encoding="utf-8")


async def test_around_parses_fixture_and_sends_expected_params():
    seen = {}

    def handler(req: httpx.Request):
        seen.update(req.url.params)
        return httpx.Response(200, text=_file("opinet_around_gasoline.json"))

    src, quota = _source(handler)
    items = await src.around(310000, 552000, "gasoline")
    raw = json.loads(_file("opinet_around_gasoline.json"))["RESULT"]["OIL"]
    assert len(items) == len(raw) == 47
    assert items[0].station_id == "A0001257"
    assert items[0].brand == "GSC" and items[0].price == 1820
    assert 126.9 < items[0].lon < 127.1 and 37.4 < items[0].lat < 37.7
    assert seen["prodcd"] == "B027" and seen["radius"] == "5000" and seen["out"] == "json"
    assert quota.count == 1


async def test_detail_parses_fixture():
    src, _ = _source(lambda r: httpx.Response(200, text=_file("opinet_detail_1.json")))
    d = await src.detail("A0001257")
    assert d.address == "서울 성북구 보문로 27 (보문동7가)"
    assert d.has_carwash is True and d.is_kpetro is False
    fuels = {p.fuel: p.price for p in d.prices}
    assert fuels == {"gasoline": 1820, "diesel": 1799}  # C004(등유)는 제외
    assert d.prices[0].updated_at.isoformat() == "2026-11-19T17:59:54+09:00"


async def test_retry_twice_then_success_counts_each_attempt():
    calls = []

    def handler(req):
        calls.append(1)
        if len(calls) < 3:
            return httpx.Response(500)
        return httpx.Response(200, text=_file("opinet_detail_1.json"))

    src, quota = _source(handler)
    await src.detail("A0001257")
    assert len(calls) == 3 and quota.count == 3


async def test_gives_up_after_two_retries():
    calls = []

    def handler(req):
        calls.append(1)
        return httpx.Response(500)

    src, _ = _source(handler)
    with pytest.raises(FetchError):
        await src.detail("X")
    assert len(calls) == 3


async def test_quota_exceeded_makes_zero_http_calls():
    calls = []

    def handler(req):
        calls.append(1)
        return httpx.Response(200, text="{}")

    src, _ = _source(handler, limit=0)
    with pytest.raises(QuotaExceeded):
        await src.around(1, 1, "diesel")
    assert calls == []


def test_kst_day_boundary():
    assert str(kst_today(datetime(2026, 11, 19, 14, 59, tzinfo=UTC))) == "2026-11-19"
    assert str(kst_today(datetime(2026, 11, 19, 15, 0, tzinfo=UTC))) == "2026-11-20"


async def test_4xx_is_not_retried():
    calls = []

    def handler(req):
        calls.append(1)
        return httpx.Response(404)

    src, quota = _source(handler)
    with pytest.raises(FetchError):
        await src.detail("X")
    assert len(calls) == 1 and quota.count == 1


async def test_malformed_response_becomes_fetch_error():
    src, _ = _source(lambda r: httpx.Response(200, json={"RESULT": {"OIL": []}}))
    with pytest.raises(FetchError):
        await src.detail("X")
