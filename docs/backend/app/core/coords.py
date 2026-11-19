"""오피넷 KATEC <-> WGS84 변환 (SPEC 5.1)."""
from pyproj import Transformer

KATEC_PROJ = (
    "+proj=tmerc +lat_0=38 +lon_0=128 +k=0.9999 +x_0=400000 +y_0=600000 "
    "+ellps=bessel +units=m +towgs84=-115.80,474.99,674.11,1.16,-2.31,-1.63,6.43"
)

_to_wgs = Transformer.from_crs(KATEC_PROJ, "EPSG:4326", always_xy=True)
_from_wgs = Transformer.from_crs("EPSG:4326", KATEC_PROJ, always_xy=True)


def katec_to_wgs84(x: float, y: float) -> tuple[float, float]:
    """(x, y) KATEC -> (lon, lat)."""
    lon, lat = _to_wgs.transform(x, y)
    return lon, lat


def wgs84_to_katec(lon: float, lat: float) -> tuple[float, float]:
    x, y = _from_wgs.transform(lon, lat)
    return x, y
