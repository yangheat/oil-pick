# 결정 기록

SPEC과 다르게 정한 것과 `[확인 필요]` 항목의 검증 결과를 적는다. 최신 항목을 위에 둔다.

형식:

```
## YYYY-MM-DD 제목
- 대상: SPEC 몇 장 어느 항목
- 확인한 사실: (출처 URL 또는 fixture 파일)
- 결정:
- SPEC 수정 여부:
```

## 2026-11-19 M1 구현 결정

- 대상: SPEC 5.2, 4, 5.1
- 확인한 사실:
  - 오피넷 요청: `GET https://www.opinet.co.kr/api/{aroundAll.do|detailById.do}` 파라미터 `code, out=json`, around는 `x, y, radius, prodcd(B027 휘발유/D047 경유/B034 고급휘발유), sort`, detail은 `id`. 실호출로 동작 확인(2026-11-19). `K015`(LPG)는 문서 기준이며 M1에서 호출하지 않는다.
  - 시범 지역 수집 1회 결과: 격자 21점 x 2유종 = 42회 + 상세 228회 = 270회(내부 차단 기준)에서 중단. 주유소 633곳, 가격 휘발유 632·경유 633·고급휘발유 139. 상세는 633곳 중 228곳만 채웠다. 나머지 405곳은 오래된 순으로 매일 채워져 약 2일 안에 끝난다.
  - 오피넷 반경 검색은 최대 50건 응답으로 알려져 있다(이번 호출은 모두 50 미만). 50건에 닿으면 경고 로그를 남긴다(누락 가능성).
  - KATEC 변환은 카카오 로컬이 돌려준 같은 주유소 위치(`tests/fixtures/katec_ground_truth.json`, 8곳)와 비교해 50m 이내.
- 결정:
  - 상세 가격의 `fetched_at`은 오피넷 `TRADE_DT/TRADE_TM`(KST)을 쓰고, 검색 가격은 수집 시각을 쓴다. 더 오래된 값으로 덮어쓰지 않는다. 36시간 신선도 판정이 실제 거래 시각을 따르게 하기 위함.
  - 쿼터는 재시도 시도마다 1회씩 센다(실제 호출이므로). 상세 채우기는 남는 쿼터를 모두 쓴다(SPEC 5.2 "남는 쿼터로").
  - DB 연결은 기본 `ssl: False`(`DATABASE_SSL=true`로 켬). asyncpg가 ssl 미지정 시 홈 디렉터리 인증서를 읽다가 한글 사용자명 경로에서 `Illegal byte sequence`로 실패했다.
  - 통합 테스트는 개발 DB가 아닌 `oilpick_test` DB를 쓴다(TRUNCATE로 수집 데이터가 지워지는 것을 막기 위함).
  - `httpx` 로거를 WARNING으로 올린다. INFO 로그에 요청 URL(= 오피넷 API 키)이 남는 것을 발견해 막았다.
  - `.env.example`은 변수 이름을 새로 정했다: `DATABASE_URL, DATABASE_SSL, OPINET_API_KEY, KAKAO_REST_API_KEY, PRICE_SOURCE`. 기존 `.env`의 이름과 맞는지는 사용자가 확인한다.
- SPEC 수정 여부: 불필요.

## 2026-11-19 내비 실기기 결과와 M0 완료 기준 조정

- 대상: SPEC 4, 8.2, 10장 M0
- 확인한 사실(사용자 실기기 테스트):
  - 네이버지도: `nmap://route/car`에 `v1lat/v1lng/v1name`을 넣은 링크로 앱이 열리고 경유지가 표시됨.
  - TMAP: `tmap://route?goalx=&goaly=&goalname=` 링크로 앱이 열리고 목적지만 설정됨. 경유지를 넣는 방법은 찾지 못함.
  - 카카오내비: URL 스킴이 없고 SDK(`kakao_flutter_sdk_navi`)가 필요해 M0에서 테스트하지 못함.
  - 테스트한 기기 OS와 앱 버전은 기록하지 않았다. M4 실기기 테스트에서 함께 적는다.
- 결정:
  - 네이버지도는 경유지 안내를 지원한다.
  - TMAP은 SPEC 8.2의 폴백대로 "주유소만 안내"(목적지=주유소)로 동작시키고 버튼 문구를 바꾼다. 경유지 방법은 SK open API 커뮤니티 문의 등으로 찾으면 그때 바꾼다.
  - 카카오내비 실기기 확인은 M4로 옮긴다(M4 준비물인 카카오 네이티브 앱 키 필요). SPEC 10장 M0 완료 기준을 이에 맞춰 고쳤다.
- SPEC 수정 여부: 4장 표(카카오 로컬 한도, TMAP·네이버 행), 5.2, 6.2, 10장 M0 완료 기준을 수정했다.

## 2026-11-19 M0 검증 결과 (1차)

### 카카오 길찾기: waypoints 동작, 도로 종별 필드 없음
- 대상: SPEC 6.2 2단계, 6단계
- 확인한 사실: 실호출 `backend/tests/fixtures/kakao_directions_base.json`, `kakao_directions_waypoint.json`. `GET https://apis-navi.kakaomobility.com/v1/directions?origin=x,y&destination=x,y[&waypoints=x,y]&priority=RECOMMEND`, 헤더 `Authorization: KakaoAK {REST키}`. 둘 다 HTTP 200, `result_code=0`.
  - 경유 호출 시 `sections`가 2개(출발→경유, 경유→도착)이고 `summary.waypoints`에 `{name, x, y}`가 돌아온다.
  - `roads` 항목의 필드는 `name, distance, duration, traffic_speed, traffic_state, vertexes`뿐이다. 도로 종별 필드는 없다.
  - 고속도로는 이름으로 구분된다(예: "경부고속도로", "용인서울고속도로").
- 결정: 고속도로 판정은 도로명에 "고속도로"·"고속화도로" 포함 여부로 한다(SPEC 그대로). 단 도로명에 "고속도로"가 없는 자동차전용도로(예: 올림픽대로로 추정)는 일반 구간으로 취급될 수 있다. 이번 fixture에는 그런 도로가 없어 실응답으로 확인하지 못했다. M2에서 해당 경로 fixture를 확보해 검증한다.
- SPEC 수정 여부: 6.2의 `[확인 필요]` 두 곳(도로 종별 필드, waypoints 사용 가능 여부)을 "확인됨"으로 고친다. 과금은 아래 미해결.
- 주의: fixture는 테스트 재생 전용이다. SPEC 4의 "응답 저장·캐싱 금지"는 서비스 런타임 기준이고, fixture를 서버 응답에 쓰지 않는다.

### 네이버지도 경유지 파라미터
- 대상: SPEC 4, 8.2
- 확인한 사실: 공식 문서 https://guide.ncloud-docs.com/docs/en/application-maps-url-scheme-vpc. `nmap://route/car?slat&slng&sname&dlat&dlng&dname&v1lat&v1lng&v1name…v5…&appname=`. 경유지 최대 5개(v1~v5). `appname` 필수(Android applicationId / iOS bundle ID). 좌표는 위경도(WGS84 범위 표기). 문서 예시에 표에 없는 `secoords`, `decoords`, `v1ecoords`가 있으나 설명이 없어 쓰지 않는다. Android 패키지 `com.nhn.android.nmap`, 스토어 `market://details?id=com.nhn.android.nmap`, iOS `LSApplicationQueriesSchemes`에 `nmap`, 앱스토어 id311867728.
- 결정: 경유지 1개를 `v1lat/v1lng/v1name`으로 전달한다. 실기기 동작 확인은 결과표(M0 사용자 확인)로 마무리한다.
- SPEC 수정 여부: 불필요.

### 카카오 로컬 키워드 검색 무료 한도
- 대상: SPEC 4
- 확인한 사실: 공식 쿼터 문서 https://developers.kakao.com/docs/ko/getting-started/quota. 키워드로 장소 검색 일 100,000건. 무료 쿼터는 개발자 계정에서 카카오맵 API를 처음 활성화한 앱에만 제공. 초과 시 HTTP 400, 코드 -10.
- 결정: 내부 차단 기준 90,000건/일(한도의 90%).
- SPEC 수정 여부: 4장 표의 한도 칸을 "100,000회/일"로 고친다.
- 실응답: 사용자가 카카오맵 서비스를 켠 뒤(처음에는 403 `disabled OPEN_MAP_AND_LOCAL service`) 호출해 `backend/tests/fixtures/kakao_local_keyword.json`을 확보했다. HTTP 200, 최상위 `documents`·`meta`. 문서 항목 필드는 `place_name, address_name, road_address_name, x(경도), y(위도), id, phone, category_*, distance, place_url`. SPEC 7장 `/v1/places` 응답(`name, address, lat, lng`)으로 매핑하며, `x`·`y`는 문자열이다.

### 오피넷 실응답 확보, 상세 응답에 셀프 여부 필드 없음 (해소)
- 대상: SPEC 5.2 (상세 응답 셀프 여부 필드), 5.1 스키마
- 확인한 사실: 사용자가 키를 재발급한 뒤 정상 동작. fixture `backend/tests/fixtures/opinet_around_gasoline.json`, `opinet_around_diesel.json`(각 47곳, 서울시청 부근 반경 5km), `opinet_detail_1.json`, `opinet_detail_25.json`.
  - `aroundAll.do` 항목 필드: `UNI_ID, POLL_DIV_CD, OS_NM, PRICE, DISTANCE, GIS_X_COOR, GIS_Y_COOR`. 주소·세차·셀프 정보는 없다. 브랜드 코드 `GSC, HDO, SKE, SOL`을 확인했다.
  - `detailById.do` 필드: `UNI_ID, POLL_DIV_CO, GPOLL_DIV_CO, OS_NM, VAN_ADR, NEW_ADR, TEL, SIGUNCD, LPG_YN, MAINT_YN, CAR_WASH_YN, KPETRO_YN, CVS_YN, GOOD_YN, GOOD_YN5, GIS_X_COOR, GIS_Y_COOR, OIL_PRICE[{PRODCD, PRICE, TRADE_DT, TRADE_TM}]`.
  - 주의: 브랜드 필드 이름이 검색 응답은 `POLL_DIV_CD`, 상세 응답은 `POLL_DIV_CO`로 다르다. 어댑터에서 둘 다 처리한다.
  - 상세에 셀프 여부 필드가 없다. `CAR_WASH_YN`(세차), `KPETRO_YN`(품질인증)은 있다. `OIL_PRICE`의 `TRADE_DT/TRADE_TM`(예: 20261119/175954)을 가격 갱신 시각으로 쓸 수 있다. 상세는 유종별 가격을 주며 상세 호출마다 쿼터 1회를 쓴다.
- 결정: SPEC 5.2의 지시대로 셀프 필터를 UI에서 숨긴다. `stations.is_self`는 null로 둔다(스키마는 그대로). 주유소명에 "셀프"가 들어간 경우가 있으나(47곳 중 3곳) 이름 추정은 부정확해서 쓰지 않는다.
- SPEC 수정 여부: 5.2의 `[확인 필요]`를 "상세 응답에 셀프 여부 없음"으로 고친다.

### (이전 기록) 오피넷 키가 빈 결과를 돌려줌
- 대상: SPEC 5.2 (상세 응답 셀프 여부 필드)
- 결과: 위 항목에서 해소. 원인은 기존 키가 서버에서 인식되지 않은 것이었고 재발급으로 풀렸다.
- 확인한 사실: `aroundAll.do`(휘발유·경유, sort 1·2, 반경 3·5km, xml·json, http·https)와 좌표가 필요 없는 `avgSidoPrice.do`, `avgAllPrice.do`, `lowTop10.do` 모두 HTTP 200에 데이터가 빈 `OIL` 배열이다. 오류 메시지는 없다.
  - `.env`의 키는 오피넷 마이페이지(인증키 발급내역)에 표시된 키와 글자 하나까지 일치한다(길이 42, 따옴표·공백 없음).
  - 마이페이지의 호출건수가 `0 / 300`으로, 위 호출이 한 건도 집계되지 않았다.
  - 브라우저 User-Agent로 호출해도, 잘못된 키(`INVALIDKEY`)로 호출해도 응답이 완전히 같다. 즉 서버가 이 키를 인식하지 않는다.
  - 일반 API 인증키에는 IP 등록 항목이 없다(마이페이지 화면 확인). 앞서 쓴 "IP 불일치" 추정은 철회한다.
- 결정: 키 활성화 지연(발급 직후), 또는 이 PC 네트워크에서의 호출 차단 가운데 하나로 본다. 사용자가 다른 브라우저에서 같은 URL을 열어 데이터가 오는지 확인하고, 안 되면 오피넷에 문의한다. 그때까지 `opinet_*` fixture와 셀프 여부 필드 확인은 보류한다. (비어 있는 응답 파일은 삭제했다.)
- SPEC 수정 여부: 보류.

### TMAP: 공식 문서를 찾지 못함 (미해결)
- 대상: SPEC 4, 8.2
- 확인한 사실: 공식 앱 연동 문서를 검색으로 찾지 못했다. 커뮤니티 글에는 `tmap://route?goalx=&goaly=&goalname=`(안드로이드)과 `rGoName/rGoX/rGoY`(iOS) 두 가지가 보이고 경유지 파라미터는 나오지 않는다. 비공식 정보이므로 구현 근거로 쓰지 않는다.
- 결정: 사용자 실기기 테스트와 SK open API 커뮤니티 문의 결과로 확정한다. 확정 전에는 SPEC 8.2의 폴백대로 "주유소만 안내"로 동작시키는 것을 기본값으로 둔다.
- SPEC 수정 여부: 확정 후.

### 환경 메모
- Python: `python`이 Store 스텁이라 `python --version` 실행 시 Python install manager가 3.15.2를 자동 설치했다. SPEC은 3.12를 요구해서 `py install 3.12`로 3.12.10을 추가했다. 지금 `python`은 3.15.2, `py -3.12`는 3.12.10이다. M1에서 `py -3.12 -m venv backend/.venv`로 가상환경을 만든다. 종료 검사 훅은 `backend/.venv`가 있으면 그것을, 없으면 현재 인터프리터를 쓴다.
- git 저장소는 `C:\src\oil-pick`(프로젝트 루트 `docs`의 상위)에 생성되어 있고 커밋은 아직 없다. `docs/.gitignore`가 `.env`를 제외함을 `git check-ignore`로 확인했다. 첫 커밋 전에 `git status`로 `.env`가 빠졌는지 다시 본다.

## 미해결 `[확인 필요]` 목록

- [x] 카카오 로컬 키워드 검색 무료 한도 (SPEC 4): 100,000건/일, 실응답 fixture 확보
- [ ] TMAP 딥링크 실행의 무료 한도 적용 여부, 경유지 파라미터 (SPEC 4, 8.2): 목적지 링크만 실기기에서 동작, 경유지 방법은 찾지 못해 "주유소만 안내"로 동작(한도 적용 여부는 미확인)
- [x] 네이버지도 경유지 파라미터 (SPEC 4, 8.2): 문서와 실기기로 확인
- [x] 오피넷 상세 응답의 셀프 여부 필드 (SPEC 5.2): 없음, 셀프 필터는 UI에서 숨김
- [x] 카카오 길찾기 응답의 도로 종별 필드 (SPEC 6.2): 없음, 도로명으로 판정
- [ ] 카카오 길찾기 waypoints 과금 기준 (SPEC 6.2): 사용 가능은 확인, 과금은 카카오모빌리티 문의 필요(SPEC 11-3)
