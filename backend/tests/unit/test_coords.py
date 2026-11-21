import math

from app.core.coords import katec_to_wgs84, wgs84_to_katec


def _dist_m(a, b):
    return math.hypot((a[0] - b[0]) * 88000, (a[1] - b[1]) * 111000)


def test_katec_matches_real_locations_within_50m(fx):
    """오피넷 KATEC 좌표를 변환한 값이 카카오 로컬이 돌려준 같은 주유소 위치와 50m 이내."""
    cases = fx("katec_ground_truth.json")
    assert len(cases) >= 3
    for c in cases:
        got = katec_to_wgs84(*c["katec"])
        err = _dist_m(got, c["kakao_lonlat"])
        assert err <= 50, f"{c['name']}: {err:.1f}m"


def test_roundtrip():
    x, y = wgs84_to_katec(126.9779, 37.5663)
    lon, lat = katec_to_wgs84(x, y)
    assert abs(lon - 126.9779) < 1e-7 and abs(lat - 37.5663) < 1e-7
