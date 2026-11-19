"""경로 검색 엔진 (SPEC 6.2, 6.4): 가짜 저장소·가짜 경로 제공자로 검증한다."""
from datetime import UTC, datetime, timedelta

import pytest

from app.adapters.base import LatLng, Road, Route, RouteError
from app.core.constants import (
    ESTIMATE_FACTOR,
    MAX_VERIFY_CALLS,
    RESULT_LIMIT,
    VERIFY_TOP_N,
)
from app.core.quota import QuotaExceeded
from app.domain.search import (
    CorridorQuery,
    SearchParams,
    StationRow,
    nearby_search,
    route_search,
)

NOW = datetime(2026, 11, 20, 3, 0, tzinfo=UTC)
ORIGIN = LatLng(37.50, 127.00)
DEST = LatLng(37.40, 127.00)
BASE = Route(20000, 1800, [Road("일반로", [(127.0, 37.5), (127.0, 37.45)]),
                           Road("경부고속도로", [(127.0, 37.45), (127.0, 37.4)])])
P = SearchParams("gasoline", 40, 12.0)


def row(sid: str, price: int, perp: float) -> StationRow:
    return StationRow(sid, f"주유소{sid}", "SKE", 37.45, 127.001, price, NOW - timedelta(hours=1),
                      None, True, False, perp)


class FakeRepo:
    def __init__(self, rows):
        self.rows = rows
        self.queries: list[CorridorQuery] = []

    async def corridor(self, q):
        self.queries.append(q)
        return list(self.rows)

    async def nearby(self, center, radius_m, fuel, fresh_after):
        self.nearby_args = (center, radius_m, fuel, fresh_after)
        return list(self.rows)


class FakeRouter:
    """via 좌표가 아니라 호출 순서로 구분하기 어려우므로 station lat으로 우회량을 정한다."""

    def __init__(self, detours: dict[float, tuple[int, int] | Exception] | None = None,
                 base: Route | Exception = BASE):
        self.detours = detours or {}
        self.base = base
        self.via_calls: list[LatLng] = []

    async def route(self, origin, destination, priority, via=None):
        if via is None:
            if isinstance(self.base, Exception):
                raise self.base
            return self.base
        self.via_calls.append(via)
        d = self.detours.get(via.lat, (500, 60))
        if isinstance(d, Exception):
            raise d
        return Route(BASE.distance_m + d[0], BASE.duration_s + d[1], [])


def rows_with_lat(specs):
    """specs: [(sid, price, perp)] -> 각 row의 lat을 고유하게 해서 FakeRouter가 구분하게 한다."""
    out = []
    for i, (sid, price, perp) in enumerate(specs):
        r = row(sid, price, perp)
        out.append(StationRow(**{**r.__dict__, "lat": 37.0 + i / 100}))
    return out


async def _search(repo, router, params=P):
    return await route_search(ORIGIN, DEST, "recommend", params, repo, router, NOW)


async def test_corridor_query_uses_highway_split_and_freshness():
    repo = FakeRepo([])
    await _search(repo, FakeRouter())
    q = repo.queries[0]
    assert q.fuel == "gasoline"
    assert q.fresh_after == NOW - timedelta(hours=36)
    assert q.highway == [[(127.0, 37.45), (127.0, 37.4)]]
    assert q.general == [[(127.0, 37.5), (127.0, 37.45)]]
    assert q.line == [(127.0, 37.5), (127.0, 37.45), (127.0, 37.4)]
    assert (q.corridor_m, q.highway_corridor_m, q.start_skip_m) == (800, 150, 300)


async def test_presort_verify_top_n_and_final_order():
    rows = rows_with_lat([("a", 1600, 100), ("b", 1605, 50), ("c", 1650, 10),
                          ("d", 1700, 10), ("e", 1720, 10)])
    # 실측 우회: a는 크게(2,900m) 돌아서 순위가 b 뒤로 내려간다.
    router = FakeRouter({37.0: (2900, 300), 37.01: (100, 20), 37.02: (0, 0)})
    res = await _search(FakeRepo(rows), router)
    assert len(router.via_calls) == VERIFY_TOP_N
    ids = [c.row.station_id for c in res.candidates]
    assert ids == ["b", "a", "c", "d", "e"]
    assert [c.verified for c in res.candidates] == [True, True, True, False, False]
    assert res.baseline_price == 1650 and res.degraded is None
    b = res.candidates[0]
    assert (b.detour_m, b.detour_s) == (100, 20)
    assert b.gross_saving == (1650 - 1605) * 40
    assert b.net_saving == round((1650 - 1605) * 40 - 0.1 / 12 * 1605)
    d = res.candidates[3]
    assert d.detour_m == pytest.approx(10 * ESTIMATE_FACTOR) and d.detour_s is None


async def test_negative_detour_is_zero():
    rows = rows_with_lat([("a", 1600, 100), ("b", 1700, 10), ("c", 1800, 10)])
    res = await _search(FakeRepo(rows), FakeRouter({37.0: (-300, -40)}))
    a = res.candidates[0]
    assert (a.detour_m, a.detour_s, a.verified) == (0, 0, True)


async def test_over_limit_dropped_and_supplemented_once():
    rows = rows_with_lat([(s, 1600 + i, 10) for i, s in enumerate("abcdefgh")])
    over = (3001, 10)
    router = FakeRouter({37.0: over, 37.01: (100, 700), 37.02: over,  # 상위 3개 모두 탈락(거리/시간)
                         37.03: over, 37.04: (200, 30)})  # 보충 2개 중 d도 탈락, 더 보충하지 않는다
    res = await _search(FakeRepo(rows), router)
    assert len(router.via_calls) == MAX_VERIFY_CALLS == 5
    ids = [c.row.station_id for c in res.candidates]
    assert ids == ["e", "f", "g", "h"]
    assert res.candidates[0].verified and not any(c.verified for c in res.candidates[1:])


async def test_single_drop_supplements_one():
    rows = rows_with_lat([(s, 1600 + i, 10) for i, s in enumerate("abcde")])
    router = FakeRouter({37.01: (3500, 100)})
    res = await _search(FakeRepo(rows), router)
    assert len(router.via_calls) == 4
    assert [c.row.station_id for c in res.candidates] == ["a", "c", "d", "e"]
    assert [c.verified for c in res.candidates] == [True, True, True, False]


@pytest.mark.parametrize("err", [RouteError("x"), QuotaExceeded("kakao_directions")])
async def test_fallback_no_route_uses_straight_line(err):
    rows = rows_with_lat([("a", 1600, 100), ("b", 1700, 10), ("c", 1800, 10)])
    repo = FakeRepo(rows)
    router = FakeRouter(base=err)
    res = await _search(repo, router)
    assert res.degraded == "no_route" and res.route is None
    assert router.via_calls == []
    q = repo.queries[0]
    assert q.line == [(ORIGIN.lng, ORIGIN.lat), (DEST.lng, DEST.lat)] and q.highway == []
    assert all(not c.verified for c in res.candidates)
    assert res.candidates[0].detour_m == pytest.approx(100 * ESTIMATE_FACTOR)
    assert res.baseline_price == 1700


@pytest.mark.parametrize("err", [RouteError("x"), QuotaExceeded("kakao_directions")])
async def test_fallback_estimated_detour_when_verification_fails(err):
    rows = rows_with_lat([("a", 1600, 100), ("b", 1700, 10), ("c", 1800, 10)])
    router = FakeRouter({37.0: err, 37.01: err, 37.02: err})
    res = await _search(FakeRepo(rows), router)
    assert res.degraded == "estimated_detour" and res.route is BASE
    assert [c.row.station_id for c in res.candidates] == ["a", "b", "c"]
    assert not any(c.verified for c in res.candidates)
    assert res.candidates[0].detour_m == pytest.approx(240)


async def test_partial_verification_failure_keeps_estimate():
    rows = rows_with_lat([("a", 1600, 100), ("b", 1700, 10), ("c", 1800, 10)])
    res = await _search(FakeRepo(rows), FakeRouter({37.0: RouteError("x")}))
    assert res.degraded == "estimated_detour"
    got = [(c.row.station_id, c.verified) for c in res.candidates]
    assert got == [("b", True), ("c", True), ("a", False)]


async def test_fewer_than_three_candidates_hides_savings():
    rows = rows_with_lat([("a", 1700, 10), ("b", 1600, 10)])
    res = await _search(FakeRepo(rows), FakeRouter())
    assert res.baseline_price is None
    assert all(c.gross_saving is None and c.net_saving is None for c in res.candidates)
    assert [c.row.station_id for c in res.candidates] == ["b", "a"]  # 그래도 싼 곳이 먼저


async def test_no_candidates():
    res = await _search(FakeRepo([]), FakeRouter())
    assert res.candidates == [] and res.baseline_price is None and res.degraded is None


async def test_tie_broken_by_shorter_detour():
    rows = rows_with_lat([("a", 1600, 10), ("b", 1600, 10), ("c", 1700, 10), ("d", 1700, 10)])
    router = FakeRouter({37.0: (300, 30), 37.01: (300, 30), 37.02: (0, 0)})
    res = await _search(FakeRepo(rows), router, SearchParams("gasoline", 40, float("inf")))  # 우회비용 0
    # a, b 순이득 동률(우회비용 무시), 동률이면 우회 짧은 쪽이 먼저 -> 같은 우회면 id 순
    assert [c.row.station_id for c in res.candidates][:2] == ["a", "b"]
    res2 = await _search(FakeRepo(rows), FakeRouter({37.0: (900, 30), 37.01: (300, 30)}),
                         SearchParams("gasoline", 40, float("inf")))
    assert [c.row.station_id for c in res2.candidates][:2] == ["b", "a"]


async def test_tie_uses_rounded_net_saving():
    # A: (1603-1600)x40 - 1.0km/12x1600 = -13.3 -> -13
    # B: 0 - 0.1km/12x1603 = -13.4 -> -13. 반올림 값이 같으므로 우회 짧은 B가 먼저
    rows = rows_with_lat([("A", 1600, 10), ("B", 1603, 10), ("C", 1700, 10)])
    res = await _search(FakeRepo(rows), FakeRouter({37.0: (1000, 100), 37.01: (100, 20)}))
    a, b = (next(c for c in res.candidates if c.row.station_id == s) for s in "AB")
    assert a.net_saving == b.net_saving == -13
    assert [c.row.station_id for c in res.candidates][:2] == ["B", "A"]


async def test_result_limit():
    rows = rows_with_lat([(f"s{i:02}", 1600 + i, 10) for i in range(15)])
    res = await _search(FakeRepo(rows), FakeRouter())
    assert len(res.candidates) == RESULT_LIMIT


async def test_amount_mode_uses_amount_over_price():
    rows = rows_with_lat([("a", 1600, 0), ("b", 1650, 0), ("c", 1700, 0)])
    res = await _search(FakeRepo(rows), FakeRouter({37.0: (0, 0)}),
                        SearchParams("gasoline", 40, 12.0, amount_krw=50_000))
    a = res.candidates[0]
    assert a.gross_saving == 1563  # 50 x 31.25L = 1,562.5 -> 반올림


async def test_nearby_mode():
    rows = [row("a", 1600, 1000), row("b", 1650, 200), row("c", 1700, 100)]
    repo = FakeRepo(rows)
    res = await nearby_search(ORIGIN, 3000, P, repo, NOW)
    assert repo.nearby_args == (ORIGIN, 3000, "gasoline", NOW - timedelta(hours=36))
    assert res.baseline_price == 1650 and res.route is None and res.degraded is None
    a = next(c for c in res.candidates if c.row.station_id == "a")
    assert a.detour_m == pytest.approx(1000 * 2 * 1.4) and not a.verified
    assert a.net_saving == round(50 * 40 - 2.8 / 12 * 1600)
    assert [c.row.station_id for c in res.candidates] == ["a", "b", "c"]
