"""순이득 공식 (SPEC 6.3)."""
import math
from collections.abc import Sequence


def round_half_up(x: float) -> int:
    return math.floor(x + 0.5)


def median_price(prices: Sequence[int]) -> int:
    """후보 가격의 중앙값(원). 짝수 개면 가운데 두 값의 평균을 반올림한다."""
    s = sorted(prices)
    n = len(s)
    if n == 0:
        raise ValueError("가격 없음")
    mid = n // 2
    return s[mid] if n % 2 else round_half_up((s[mid - 1] + s[mid]) / 2)


def fill_liters(price: int, liters: float, amount_krw: int | None) -> float:
    """주유량(L). 금액 기준이면 amount_krw / price."""
    return amount_krw / price if amount_krw else liters


def detour_cost(detour_m: float, kmpl: float, price: int) -> float:
    return (detour_m / 1000) / kmpl * price


def gross_saving(baseline: int, price: int, liters: float) -> float:
    return (baseline - price) * liters


def net_saving(baseline: int, price: int, liters: float, detour_m: float, kmpl: float) -> int:
    return round_half_up(gross_saving(baseline, price, liters) - detour_cost(detour_m, kmpl, price))
