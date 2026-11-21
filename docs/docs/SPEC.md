# 주유픽(OilPick) 기획서

Claude Code 개발 기준 문서. `[확인 필요]` 항목은 공식 문서로 검증한 뒤 구현하고, 사실과 다르면 이 문서를 먼저 고친다. 외부 API의 필드명·파라미터명을 추측으로 채우지 않는다.

## 1. 서비스 개요

**한 줄 정의**: 출발지에서 목적지까지 가는 길에서, 우회 비용을 뺀 순이득이 가장 큰 주유소를 추천하고 주력 내비 앱에 경유지로 넘겨주는 iOS/Android 앱.

**해결하는 문제**: 반경 기반 최저가 앱은 반대 방향이거나, 싸지만 돌아가는 기름값이 더 드는 주유소를 보여준다.

**핵심 가치**

1. 경로상 주유소만 추천한다.
2. 리터당 가격이 아니라 "실제 우회 거리·시간"과 "순이득(원)"을 보여준다.
3. 탭 한 번으로 [현위치 → 주유소(경유) → 목적지]를 주력 내비에서 연다.

**MVP 범위**: 시범 지역(서울) 휘발유·경유 중심. 회원가입, 지도 화면, 차계부 없음.

## 2. 비즈니스 모델

| 수익원 | 내용 |
|---|---|
| 광고 | AdMob 네이티브 1곳 + 배너 1곳 (8.3) |
| 광고 제거 | 일회성 인앱 구매 3,300원, 비소모성 (8.4) |

원칙: 추천 순위는 광고와 무관하다. 내비 실행 흐름을 막는 광고(전면·보상형·오프닝)는 넣지 않는다. 오피넷 수익화 협의가 끝나기 전에는 광고와 구매를 서버 플래그로 꺼둔 채 출시할 수 있어야 한다.

비용 원칙: 외부 API는 무료 한도 안에서만 호출하고, 한도 근처에서 자동으로 추정 모드로 전환한다(6.2의 8단계).

## 3. 기술 결정

| 영역 | 결정 |
|---|---|
| 앱 | Flutter, Riverpod, dio |
| 백엔드 | Python 3.12, FastAPI, SQLAlchemy 2(async) + asyncpg, Alembic, APScheduler |
| DB | PostgreSQL 16 + PostGIS 3 (Redis 없음) |
| 경로 엔진 | 카카오모빌리티 자동차 길찾기 단일 |
| 장소 검색 | 카카오 로컬 키워드 검색(백엔드 프록시) |
| 로컬 개발 | docker-compose (postgis + api) |

```
/backend   app/{api,core,domain,adapters,jobs}, tests/{unit,integration,fixtures}, alembic/
/app       lib/{features,core,navi,ads,purchase}, test/
/docs      SPEC.md, DECISIONS.md
docker-compose.yml, .env.example
```

## 4. 외부 의존성

| 서비스 | 용도 | 무료 한도 | 내부 차단 기준 | 제약 |
|---|---|---|---|---|
| 오피넷 일반 API | 반경 내 주유소·가격, 상세 | 300회/일 (제휴 시 1,500) | 270 | 출처 표기 필수, 수익화는 사전 협의 |
| 오피넷 프리미엄 API | 지역별 전체 기본정보·가격 | 1,500회/일 | 1,350 | 제휴 계약, 호출 IP 등록 |
| 카카오모빌리티 길찾기 | 기본 경로, 경유 경로 | 10,000건/일 | 9,000 | 응답 저장·캐싱 금지 |
| 카카오 로컬 | 목적지 검색 | 100,000회/일 | 90,000 | 응답 저장 금지 |
| 카카오내비 | 경유지 안내 실행 | - | - | URL 스킴 없음, SDK 필수 |
| TMAP | 경유지 안내 실행 | `[확인 필요]` | - | 공식 앱 연동은 SDK + 개발자센터 앱 키 인증(앱 키 기준 일일 사용량 관리)이 필요하다. 경유지 키(`rV1*`)는 SDK에만 문서화돼 있고 URL로 되는지는 미확인. 목적지만(`goalx/goaly`)은 실기기 확인(M0) |
| 네이버지도 | 경유지 안내 실행 | - | - | `nmap://route/car`의 `v1lat/v1lng/v1name`(최대 5개), `appname` 필수. 실기기 확인(M0) |

- 외부 호출은 `adapters/`의 인터페이스 구현으로만 한다: `PriceSource`, `RouteProvider`, `PlaceSearchProvider`.
- 쿼터: `api_quota(provider, day, count)`를 호출 직전에 원자적으로 증가시키고(KST 기준 일자), 차단 기준을 넘으면 호출하지 않고 `QuotaExceeded`를 던진다.
- 서버는 사용자 위치·경로·검색어를 저장하지 않고 로그에도 남기지 않는다. 자체 DB에 적재하는 것은 오피넷 데이터뿐이다.

## 5. 데이터

### 5.1 스키마

```sql
stations(
  id text primary key,                 -- 오피넷 UNI_ID
  name text not null, brand text not null, address text,
  lon double precision not null, lat double precision not null,   -- WGS84
  geom geometry(Point, 5179) not null,                            -- 거리 연산용
  is_self boolean, has_carwash boolean, is_kpetro boolean,        -- null = 모름
  detail_fetched_at timestamptz, updated_at timestamptz not null
);
create index on stations using gist(geom);

prices(
  station_id text references stations(id),
  fuel text not null,                  -- gasoline | diesel | premium | lpg
  price integer not null,              -- 원/L
  fetched_at timestamptz not null,
  primary key (station_id, fuel)
);

api_quota(provider text, day date, count integer, primary key(provider, day));
events(id bigserial primary key, install_id text, name text, props jsonb, created_at timestamptz);
```

거리 연산은 모두 EPSG:5179 geometry로 한다(`ST_LineLocatePoint`가 geography를 받지 않음).

오피넷 KATEC → WGS84 변환은 pyproj로 한다.
`+proj=tmerc +lat_0=38 +lon_0=128 +k=0.9999 +x_0=400000 +y_0=600000 +ellps=bessel +units=m +towgs84=-115.80,474.99,674.11,1.16,-2.31,-1.63,6.43`

### 5.2 수집

`PriceSource` 구현 두 개를 두고 설정으로 고른다.

**general (기본)**
- 시범 지역을 `pilot_region.json`의 격자점 목록(KATEC, 최대 100점)으로 정의한다. 초기값은 서울 전역을 반경 5km 원으로 덮는 격자.
- 매일 06:30 KST에 `gasoline`, `diesel`에 대해 격자점마다 "반경 내 주유소 검색"(5,000m)을 호출해 upsert한다. 격자 수 × 2 > 200이면 기동을 실패시킨다.
- 남는 쿼터로 `detail_fetched_at`이 없거나 30일 지난 주유소의 상세정보를 오래된 순으로 채운다(부가정보, 나머지 유종 가격). 상세 응답에는 셀프 여부 필드가 없다(M0 확인). 셀프 필터는 UI에서 숨기고 `is_self`는 null로 둔다.

**premium (제휴 승인 시)**
- 최초 1회 전국 기본정보 구축, 주 1회 변경분 반영, 가격은 하루 4회(02, 08, 13, 18시) 지역별 전체 수집.

**공통**
- `fetched_at`이 36시간 넘은 가격은 검색에서 제외한다.
- 호출 실패는 2회 재시도 후 건너뛰고 실패 목록을 로그에 남긴다.

## 6. 경로 검색 엔진

### 6.1 상수 (`core/constants.py`에만 정의)

| 이름 | 값 | 의미 |
|---|---|---|
| CORRIDOR_M | 800 | 일반 구간 후보 반경 |
| HIGHWAY_CORRIDOR_M | 150 | 고속도로 구간 후보 반경(휴게소만 포함되게) |
| START_SKIP_M | 300 | 출발 직후 제외 거리 |
| ESTIMATE_FACTOR | 2.4 | 추정 우회 = 수직거리 × 이 값 |
| VERIFY_TOP_N | 3 | 실제 경유 경로로 검증할 후보 수 |
| MAX_DETOUR_M / MAX_DETOUR_S | 3000 / 600 | 초과 시 탈락 |
| RESULT_LIMIT | 10 | 응답 후보 수 |
| DEFAULT_KMPL / DEFAULT_LITERS | 12.0 / 40 | 기본 연비·주유량 |

### 6.2 처리 순서

1. **기본 경로** 1회 조회(`recommend` 또는 `distance`). 총거리, 총시간, 도로 구간별 좌표열과 도로명을 얻는다.
2. **고속도로 구간 판정**: 도로명에 "고속도로"·"고속화도로"가 있거나, 도로명이 서울 도시고속도로(올림픽대로, 강변북로, 내부순환로, 북부간선도로, 동부간선도로, 강남순환로, 분당수서로)이면 highway. 응답에 도로 종별 필드는 없다(M0 확인). 도로명으로만 판정한다.
3. **회랑 필터**(SQL 1회): 일반 구간 CORRIDOR_M, 고속도로 구간 HIGHWAY_CORRIDOR_M 이내이고 요청 유종의 유효 가격이 있는 주유소. 후보별 `progress`(ST_LineLocatePoint)와 `perp_m`(ST_Distance)을 구하고, 출발점에서 START_SKIP_M 이내는 제외한다.
4. **기준가**: 후보 가격의 중앙값. 후보가 3개 미만이면 `baseline_price = null`로 두고 절약액을 표시하지 않는다.
5. **사전 정렬**: `est_detour_m = perp_m × ESTIMATE_FACTOR`로 순이득을 계산해 내림차순.
6. **실측 검증**: 상위 VERIFY_TOP_N개를 경유지로 넣은 경로를 병렬 조회한다. `detour = 경유 경로 − 기본 경로`(음수는 0). 상한 초과 후보는 탈락시키고 다음 순위로 한 번만 보충한다(검색 1회당 경유 조회 최대 5회). waypoints 파라미터는 사용 가능하다(M0 확인). `[확인 필요: 경유지 호출의 과금 기준]`
7. **최종 정렬**: 검증 후보를 실측값으로 재계산해 순이득 내림차순(동률은 우회 거리 오름차순), 그 뒤에 미검증 후보를 `detour_verified: false`로 붙인다.
8. **폴백**: 기본 경로 조회 실패 시 출발–목적지 직선을 경로로 써서 3~5단계만 수행(`degraded: "no_route"`). 경유 검증만 실패하면 추정값으로 응답(`degraded: "estimated_detour"`).

정렬 전환(최저가순, 최소 우회순)은 앱에서 처리하고 서버를 다시 호출하지 않는다.

### 6.3 순이득 공식

```
liters       = 주유량(L). 금액 기준이면 amount_krw / price
gross_saving = (baseline_price − price) × liters
detour_cost  = (detour_m / 1000) / kmpl × price
net_saving   = round(gross_saving − detour_cost)
```

검증 예: 기준가 1,680, 가격 1,615, 40L, 우회 700m, 연비 12 → gross 2,600, cost 94, net 2,506.

### 6.4 주변 모드 (목적지 미입력)

현위치 반경(1/3/5km) 내 주유소를 조회한다. 우회는 직선거리 × 2 × 1.4 추정, 기준가는 반경 내 중앙값. 외부 길찾기 호출 없음.

## 7. 백엔드 API

공통: JSON, 좌표 WGS84 `{lat, lng}`, 헤더 `X-Install-Id`, 오류 `{code, message}`, 설치 ID당 분당 20회 제한.

`POST /v1/route-search`

```json
// 요청
{"origin":{"lat":37.498,"lng":127.027},"destination":{"lat":37.263,"lng":127.028},
 "fuel":"gasoline","liters":40,"kmpl":12.0,"priority":"recommend"}
// 응답
{"route":{"distance_m":31250,"duration_s":2710},
 "baseline_price":1680,"degraded":null,
 "candidates":[{"station_id":"A0001234","name":"OO주유소","brand":"SKE",
   "lat":37.41,"lng":127.03,"price":1615,"price_updated_at":"2026-11-19T06:31:00+09:00",
   "detour_m":350,"detour_s":60,"detour_verified":true,
   "gross_saving":2600,"net_saving":2553,
   "is_self":true,"has_carwash":true,"is_kpetro":false}],
 "source_notice":"유가정보 출처: 한국석유공사 오피넷"}
```

| 엔드포인트 | 내용 |
|---|---|
| `GET /v1/nearby?lat&lng&radius_m&fuel&liters&kmpl` | 주변 모드. candidates 형식 동일 |
| `GET /v1/stations/{id}` | 기본정보, 전 유종 가격과 갱신 시각 |
| `GET /v1/places?q&lat&lng` | `[{name, address, lat, lng}]` 최대 10건 |
| `GET /v1/config` | `{ads_enabled, purchase_enabled}`. 환경변수로 제어 |
| `POST /v1/events` | `{name, props}`. 허용: `search_done`, `card_opened`, `navi_launched`, `ad_impression`, `remove_ads_purchased`. 좌표·검색어 포함 시 400 |
| `GET /healthz` | DB 연결, 마지막 수집 시각, 당일 쿼터 사용량 |

## 8. 앱

### 8.1 화면

1. **온보딩**(최초 1회): 주력 내비 선택 → 유종 → 위치 권한(앱 사용 중만). 주유량·연비는 묻지 않고 기본값(DEFAULT_LITERS·DEFAULT_KMPL)으로 계산한다(DECISIONS 2026-11-20).
2. **홈**: 목적지 검색창, 즐겨찾기 칩(집, 회사, 최근 5개), 주변 3km 추천 TOP 5(순위는 순이득순, 화면 제목은 "추천", DECISIONS 2026-11-20 "입력·문구 단순화"). 각 후보에는 우회 대신 현위치에서의 직선거리(\"현위치에서 약 2.3km\")를 보인다(DECISIONS 2026-11-21). 위치 권한이 없으면 주변 목록 대신 권한 안내를 보여준다.
3. **검색**: 300ms 디바운스 자동완성. 최근·즐겨찾기는 기기에만 저장.
4. **결과**: 상단에 현위치 → 목적지, 경로 옵션 탭 2개, 정렬 칩(추천순·최저가순·최소 우회순). 세차·품질인증 필터는 없다. 카드 구성:
   - 주유소명, 브랜드, 가격, 가격 갱신 시각
   - (절약 금액 문구는 화면에 쓰지 않는다. 순위만 순이득으로 정한다)
   - "우회 +350m · 1분" (미검증이면 "우회 약 +350m")
   - 주 버튼 `[{주력 내비}로 경유지 안내]`, 보조 `[다른 내비]`
   - 1위 카드에 "최적 가성비" 배지
5. **상세 바텀시트**: 전 유종 가격, 주소 복사, 경유지 안내 / 주유소만 안내.
6. **설정**: 내비·유종 변경, 집·회사 다시 설정, 광고 제거 구매와 구매 복원, 오피넷 출처, 약관·개인정보처리방침.

공통: 결과 화면 하단에 오피넷 출처 문구. 로딩 스켈레톤, 빈 결과, 오류 재시도, `degraded` 안내 배너. 주요 버튼 높이 56dp 이상.

### 8.2 내비 연동 (`lib/navi/`)

```dart
abstract class NaviLauncher {
  Future<bool> isInstalled();
  Future<void> launch({required Place destination, Place? via});  // via = 주유소
  Uri get storeUrl;
}
```

- 카카오내비: `kakao_flutter_sdk_navi`의 navigate + viaList, WGS84 좌표 옵션.
- TMAP, 네이버지도: 공식 규격으로 구현한다. 경유지 전달이 불가능하면 해당 내비는 \"주유소만 안내\"로 동작시키고 버튼 문구를 바꾼다. 네이버지도는 경유지 전달이 확인됐다(M0). TMAP은 확인된 경유지 방법이 없어 \"주유소만 안내\"로 동작한다. 경유 URL 실험은 `--dart-define=TMAP_VIA=true`로만 켠다(DECISIONS 2026-11-21).
- 미설치 시 먼저 알리고, 사용자가 고르면 스토어로 이동. iOS `LSApplicationQueriesSchemes`, Android `<queries>` 선언.

### 8.3 광고 (`lib/ads/`)

- `google_mobile_ads` 사용. 지면은 두 곳뿐이다.
  1. 결과 리스트와 홈 주변 목록의 4번째 자리 네이티브 광고 1개. "광고" 라벨 필수, 후보가 3개 이하면 표시하지 않는다.
  2. 상세 바텀시트 최하단 배너 1개.
- 금지: 전면·보상형·오프닝 광고, 1~3위 사이 삽입, 내비 실행 버튼에서 8dp 이내 배치.
- 광고 로딩 실패 시 자리를 접고, 광고 로딩이 검색 결과 표시를 막지 않는다.
- 표시 조건: `ads_enabled == true` 이고 광고 제거 미구매.
- iOS는 추적 동의 요청 없이 비개인화 광고로 시작한다. 개발 중에는 테스트 광고 ID만 쓴다.

### 8.4 광고 제거 구매 (`lib/purchase/`)

- `in_app_purchase` 사용. 비소모성 상품 1개, 상품 ID `remove_ads`, 3,300원.
- 진입점: 설정 화면, 네이티브 광고 카드의 "광고 없애기" 링크. `purchase_enabled == false`면 진입점을 숨긴다.
- 구매 상태는 스토어가 기준이다. 앱 시작 시 스토어 구매 내역을 조회해 기기 로컬 값을 갱신하고, 조회 실패 시 마지막 로컬 값을 쓴다.
- 설정에 "구매 복원" 버튼을 둔다(iOS 심사 요건).
- 회원 계정이 없으므로 서버 영수증 검증은 하지 않는다.
- 구매 완료 즉시 모든 광고 지면을 제거한다.

## 9. 테스트

- 외부 API 실응답을 `tests/fixtures/`에 저장하고 어댑터는 fixture 재생으로 테스트한다. 실호출 테스트는 `-m live`로 분리한다.
- 도메인 필수 항목: 순이득 공식, 회랑 필터(일반/고속도로), START_SKIP, 신선도 제외, 검증 탈락 후 보충, 폴백 2종, 쿼터 차단, 좌표 변환(실제 위치와 50m 이내, 3곳 이상).
- 통합: PostGIS에 fixture 주유소 50곳을 넣고 `route-search` 시나리오 3개(도심, 고속도로 포함, 후보 3개 미만).
- 앱: 정렬·필터·문구 로직, 내비 실행 인자 생성, 광고 표시 조건(플래그 × 구매 여부 4가지 조합).

## 10. 마일스톤

각 단계는 완료 기준을 통과해야 다음으로 넘어간다.

| 단계 | 내용 | 완료 기준 |
|---|---|---|
| M0 검증 | `[확인 필요]` 항목 해소, `docs/DECISIONS.md`에 기록 | 오피넷·카카오 실응답 fixture 확보, 네이버·TMAP 경유지 실기기 결과표(카카오내비는 SDK가 필요해 M4에서 확인) |
| M1 데이터 | 스키마, 좌표 변환, general 수집기, 쿼터 | 수집 1회로 시범 지역 적재, 변환 테스트 통과, 쿼터 초과 시 호출 0건 |
| M2 엔진·API | 6장, 7장 | 시나리오 3개와 폴백 테스트 통과, 로컬 p95 300ms 이하(외부 호출 제외) |
| M3 앱 UI | 8.1 | 온보딩 → 검색 → 결과 → 상세 → 설정 흐름 동작, 정렬·필터가 재호출 없이 작동 |
| M4 내비 | 8.2 | iOS·Android 실기기에서 3사 실행, 미설치 폴백 확인 |
| M5 수익화 | 8.3, 8.4 | 테스트 광고 노출, 샌드박스 구매·복원 후 광고 제거, 플래그 off 시 광고·구매 진입점 없음 |
| M6 출시 준비 | 실주행 10회 이상으로 우회 오차 기록·상수 보정, 약관 화면, 스토어 등록 정보 | 표시 우회 거리와 실제 차이의 중앙값 200m 이하 |

## 11. 사람이 할 일

1. 오피넷 API 키 발급, 제휴 신청, 광고·인앱 구매에 대한 수익화 협의.
2. 카카오 디벨로퍼스 앱 생성과 카카오맵 API 활성화, SK open API 가입.
3. 카카오모빌리티에 waypoints 과금 기준 문의.
4. 위치기반서비스사업 신고 대상 여부 확인.
5. Apple·Google 개발자 계정, AdMob 계정과 광고 단위 생성, 스토어에 `remove_ads` 상품 등록.

## 12. 작업 규칙

- 한 번에 한 마일스톤만 진행하고, 완료 기준을 실행한 결과를 보고한다.
- 이 문서와 다른 결정을 내리면 `docs/DECISIONS.md`에 이유와 함께 적는다.
- 6.1의 상수는 constants 모듈에서만 가져온다.
- 비밀 값은 `.env`로만 주입하고 커밋하지 않는다. `.env.example`을 유지한다.
- 이 문서에 없는 기능은 구현하지 않는다.
