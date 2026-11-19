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
MAX_VERIFY_CALLS = 5  # 검색 1회당 경유 경로 조회 상한(SPEC 6.2 6단계)
HIGHWAY_NAME_KEYWORDS = ("고속도로", "고속화도로")  # SPEC 6.2 2단계
# 이름에 위 낱말이 없는 서울 도시고속도로(자동차전용도로).
# 서울시설공단 관리 노선 중 전 구간이 자동차전용인 것.
# 언주로·양재대로·국회대로·우면산로는 같은 이름의 일반 구간이 길어 넣지 않는다(DECISIONS 2026-11-20).
HIGHWAY_ROAD_NAMES = (
    "올림픽대로", "강변북로", "내부순환로", "북부간선도로", "동부간선도로", "강남순환로", "분당수서로",
)

# --- 주변 모드 (SPEC 6.4) ---
NEARBY_RADII_M = (1000, 3000, 5000)
NEARBY_ROUND_TRIP = 2  # 우회 = 직선거리 x 왕복 x 굴곡 계수
NEARBY_WINDING_FACTOR = 1.4

# --- API (SPEC 7) ---
RATE_LIMIT_PER_MIN = 20
PLACES_LIMIT = 10
EVENT_NAMES = ("search_done", "card_opened", "navi_launched", "ad_impression", "remove_ads_purchased")
SOURCE_NOTICE = "유가정보 출처: 한국석유공사 오피넷"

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
