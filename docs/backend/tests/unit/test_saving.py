"""순이득 공식 (SPEC 6.3)."""
import pytest

from app.domain.saving import (
    detour_cost,
    fill_liters,
    gross_saving,
    median_price,
    net_saving,
)


def test_spec_6_3_worked_example():
    # 기준가 1,680, 가격 1,615, 40L, 우회 700m, 연비 12 -> gross 2,600, cost 94, net 2,506
    assert gross_saving(1680, 1615, 40) == 2600
    assert round(detour_cost(700, 12.0, 1615)) == 94
    assert net_saving(1680, 1615, 40, 700, 12.0) == 2506


def test_spec_7_response_example():
    # SPEC 7 응답 예: 우회 350m -> gross 2,600, net 2,553
    assert net_saving(1680, 1615, 40, 350, 12.0) == 2553


def test_amount_based_liters():
    assert fill_liters(1600, 40, 50_000) == pytest.approx(31.25)
    assert fill_liters(1600, 40, None) == 40


def test_negative_net_when_detour_costs_more():
    assert net_saving(1680, 1679, 40, 3000, 12.0) < 0


def test_median():
    assert median_price([1700, 1600, 1650]) == 1650
    assert median_price([1600, 1601]) == 1601  # 1600.5 반올림
    assert median_price([1600, 1700, 1650, 1620]) == 1635
    with pytest.raises(ValueError):
        median_price([])
