"""SPEC 6.1 상수와 수집·쿼터 상수. 다른 모듈은 여기서만 가져온다."""

# --- 경로 검색 (SPEC 6.1) ---
CORRIDOR_M = 800
HIGHWAY_CORRIDOR_M = 150
START_SKIP_M = 300
ESTIMATE_FACTOR = 2.4
VERIFY_TOP_N = 3
MAX_DETOUR_M = 3000
MAX_DETOUR_S = 600
RESULT_LIMIT = 10
DEFAULT_KMPL = 12.0
DEFAULT_LITERS = 40

# --- 수집 (SPEC 5.2) ---
OPINET_AROUND_RADIUS_M = 5000
GENERAL_FUELS = ("gasoline", "diesel")
OPINET_PRODCD = {"gasoline": "B027", "premium": "B034", "diesel": "D047", "lpg": "K015"}
OPINET_PRODCD_REV = {"B027": "gasoline", "B034": "premium", "D047": "diesel", "K015": "lpg"}
MAX_GRID_CALLS = 200  # 격자 수 x 유종 수가 이 값을 넘으면 기동 실패
PRICE_STALE_HOURS = 36
DETAIL_REFRESH_DAYS = 30
FETCH_RETRIES = 2  # 첫 시도 이후 재시도 횟수

# --- 쿼터 (SPEC 4): provider -> 내부 차단 기준(일) ---
QUOTA_LIMITS = {
    "opinet": 270,
    "opinet_premium": 1350,
    "kakao_directions": 9000,
    "kakao_local": 90000,
}
KST_OFFSET_HOURS = 9
