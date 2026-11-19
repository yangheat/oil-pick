import pytest

from app.core.constants import GENERAL_FUELS, MAX_GRID_CALLS
from app.jobs.collect import load_grid, validate_grid


def test_pilot_grid_within_budget():
    grid = load_grid()
    assert 0 < len(grid) <= 100
    assert len(grid) * len(GENERAL_FUELS) <= MAX_GRID_CALLS


def test_oversized_grid_fails_startup():
    with pytest.raises(RuntimeError):
        validate_grid([(0, 0)] * 101)
