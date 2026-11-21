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

## 2026-11-21 관리자 화면 검토(제안, 미결정)

- 대상: SPEC에 없음(새 장 후보), SPEC 2(서버 플래그), 4(쿼터), 7(`/v1/events`, `/healthz`)
- 확인한 사실: 서버가 부르는 외부 API(카카오 길찾기·로컬, 오피넷)는 `api_quota`에 일별로 이미 기록된다(재시도 포함, 실패·차단 횟수는 없음). 내비 실행(카카오내비·TMAP·네이버지도)은 기기에서 일어나 서버가 셀 수 없고, 앱은 아직 `/v1/events`를 보내지 않는다. 무료 한도에서 차단하는 구조라 현재는 과금이 생기지 않는다.
- 결정: 없음. 검토안은 `docs/ADMIN.md`. 키는 값 편집 대신 상태 보기만 권장. 범위·시점은 사용자가 정한다.
- SPEC 수정 여부: 결정 후.

## 2026-11-21 경로 계산 API와 내비 실행의 구분, 네이버 Directions 검토

- 대상: SPEC 3(경로 엔진), 4, 8.2
- 확인한 사실:
  - 경유지 주유소를 찾는 계산(기본 경로, 경유 실측, 목적지 검색)은 사용자가 고른 내비와 상관없이 서버가 카카오모빌리티 길찾기·카카오 로컬 API로 한다. 내비 선택은 "찾은 주유소를 어느 앱으로 여는가"만 정한다.
  - 네이버지도의 무료는 앱 주소(`nmap://`)로 앱을 여는 것이다(서버 호출 없음). 경로 계산용 API는 별개 상품인 네이버 클라우드 Maps Directions 15(경유지 최대 15개, 자동차만, 검색 결과상 월 3,000건 무료는 날짜 없는 요금 페이지 기준이라 미확정, 초과 단가·상업 이용 조건 미확인)다. 카카오 길찾기는 하루 10,000건이라 월 기준 약 100배 차이가 난다.
  - TMAP 경유지 URL: 앞서 조사에 더해 재검색했으나 `tmap://route`의 경유지 파라미터를 적은 공식·커뮤니티 문서를 찾지 못했다. SDK 없이 경유지를 확실히 넣는 방법은 없다(비공식 `TMAP_VIA` 실험만 남음). SDK + 앱 키로는 공식 지원(Android 샘플 경유지 5개, iOS `rV1*`).
- 결정: 경로 엔진은 카카오 단일 유지(SPEC 3). 네이버 Directions는 도입하지 않는다. 외부 호출은 `RouteProvider` 인터페이스 뒤에 있어 필요해지면 구현체를 추가할 수 있다.
- SPEC 수정 여부: 없음.

## 2026-11-21 TMAP 요금 정책 확인(SK open API FAQ)과 유료 기능 제공 아이디어

- 대상: SPEC 8.2(TMAP), 8.4(광고 제거 구매), 2장
- 확인한 사실(https://openapi.sk.com/faq, FAQ 29·30·28·24·25 원문):
  - 한도를 모두 쓰면 API 콜이 불가해지고, API 그룹별 일·월 기준이 원복되면 다시 쓸 수 있다.
  - 무료 상품은 한도 증설이 불가하다. 일 무료 건수보다 많이 쓰려면 종량제 또는 정액제 상품으로 따로 바꿔야 한다(키 교체 여부는 FAQ 31). 유료는 대시보드에서 자동결제(신용카드)를 등록해야 하고 요금은 전월 기준으로 매월 5일 청구된다.
  - 즉 무료 상품만 쓰면 초과해도 과금되지 않고 막힌다. 유료 상품은 사용자가 직접 신청해야 생긴다.
  - 확인하지 못한 것: TMAP 앱 연동(`invokeRoute`)이 어느 상품·API 그룹에 속하는지, 그 무료 건수. TMAP 메인 페이지에는 "POI 검색 일 2만 건, 경로탐색 일 1천건 등 API별 무료"라는 문구가 있으나 웹 API 기준이다. 상품 상세 페이지(svcSeq=4)는 본문이 동적으로 열려 읽지 못했다.
- 아이디어(사용자 제안, 미결정): TMAP 경유지·카카오내비를 광고 제거(유료) 구매자에게만 제공. 검토 의견은 PROGRESS "열린 항목"에 적었다. 결정은 M5 시작 전 오피넷·카카오 문의 결과를 보고 한다.
- SPEC 수정 여부: 없음.

## 2026-11-21 홈 거리 표시를 직선거리로, TMAP은 연동하는 방향

- 대상: SPEC 6.4·8.1(홈), DESIGN 7.2·7.3, SPEC 8.2(TMAP)
- 확인한 사실: 홈 목록의 "왕복 약 6.5km"는 서버의 추정 우회값(직선 x 2 x 1.4, SPEC 6.4)이라 3km 반경 안인데도 6.5km로 나와 사용자가 직관적으로 판단하기 어렵다.
- 결정(사용자):
  - 홈 목록과 홈에서 연 상세 시트는 "현위치에서 약 2.3km"(후보 좌표와 현위치의 직선거리, 하버사인)로 표시한다. 서버 응답(`detour_m`)과 SPEC 6.4 계산은 그대로 두고 앱 표시만 바꾼다. `roundTripText`를 `distanceFromText`로, `CandidateCard(roundTrip)`를 `from`(현위치)으로 바꿨다.
  - TMAP: 공식 SDK 연동으로 가는 방향이나, 경유지를 지원할 때의 한도·요금을 사용자가 앱 키 발급과 SDK 설치 후 확인하고 연동 여부를 결정한다(과금을 최대한 피하려는 의도). 그때까지 SDK 없이 현재 코드("주유소만 안내" 기본, 경유 URL 실험 스위치 `TMAP_VIA=true`)를 유지한다. 카카오맵은 내비 선택지에 추가하지 않는다(카카오내비를 잘못 말한 것). 카카오내비는 SDK 필수이며 쿼터·상업 서비스 제휴 조건은 출시 직전 문의에 포함한다.
- SPEC 수정 여부: 8.1 홈 문장에 거리 표시를 추가했다(`SPEC.md`, `docs/SPEC.md`). DESIGN.md 7.2를 고쳤다.

## 2026-11-21 TMAP 경유지 재검토, 공공데이터, 문의 시점

- 대상: SPEC 4, 8.2(TMAP), 4(오피넷)
- 확인한 사실:
  - TMAP 공식 앱 연동 가이드(https://tmapapi.tmapmobility.com/main.html): SDK(`TMapTapi.invokeRoute(routeInfo)`)의 routeInfo 파라미터 표에 목적지 `rGoName/rGoX/rGoY`(필수), 출발지 `rSt*`, 경유지 `rV1Name/rV1X/rV1Y`~`rV5*`(경유지는 X·Y가 추가 시 필수)가 있고, Android SDK 1.75에서 경유지 옵션 5개가 추가됐다. 그러나 이것은 SDK 메서드의 문서다.
  - 같은 가이드의 "API Key 설정": 지도 없이 TMAP 앱 연동만 쓸 때도 `TMapTapi.setSKTMapAuthentication("APPKEY")`로 개발자센터 앱 키 인증을 받아야 하고, 앱 키 기준으로 하루 사용량을 관리한다. SDK는 Android `.jar`, iOS 프레임워크로 배포되며 Flutter 플러그인(pub.dev)은 확인하지 못했다.
  - URL 스킴 형태(`tmap://route?rGoName=…`)는 공식 문서에 없다. 앞서 커뮤니티 글에 같은 키 이름이 보이고, M0의 `goalx/goaly/goalname`은 목적지만 실기기에서 열렸다.
  - 공공데이터포털(data.go.kr)에는 전국 주유소별 위치+가격 API가 확인되지 않았다(한국도로공사 고속도로 휴게소 주유소 가격 15076636은 무료·제한 없음이나 휴게소만, 경기도 석유판매업 현황 15059503은 가격 없음). 개별 주유소 반경 검색은 오피넷 API(apiId=3)뿐이다.
  - 오피넷 API 이용안내에는 상업적 이용 조항이 없고, 사이트 하단 저작권정책에 "석유공사 콘텐츠로 수익을 얻으려면 사전 별도 협의·허락, 출처 명시"가 있다. API 응답에 그대로 적용되는지는 미확인. 문의처 price@knoc.co.kr. 일일 한도·제휴 한도는 읽은 페이지에서 확인하지 못했다.
- 결정(사용자):
  - TMAP: 확인된 경유지 방법이 없으므로 기본은 "주유소만 안내"(`goalx/goaly`). 경유 URL(`rGo*`/`rV1*`)은 `--dart-define=TMAP_VIA=true` 실험 스위치로만 켜고 iOS 실기기에서 시험한다. 열리더라도 비공식 방식이고 앱 키 인증·사용량 관리 문제가 남는다. 공식 방식은 SDK를 네이티브로 붙이는 것인데(플랫폼 채널, 앱 키 발급, 이용약관 확인) 범위가 커서 필요해지면 따로 결정한다. 결과 목록은 목적지까지의 경로 기준 가격·우회 비교이며 내비 종류와 무관하다.
  - 카카오모빌리티 경유지 과금 문의, 위치기반서비스사업 신고 확인, 오피넷 수익화 협의는 개발 단계가 아니라 각각 출시 직전(M6), 출시 직전(M6), 수익화 전(M5 시작 전, 광고·구매를 켜기 전)에 확인한다.
- SPEC 수정 여부: 4장 TMAP 행, 8.2를 고쳤다(`SPEC.md`, `docs/SPEC.md`).

## 2026-11-21 디자인 D3(상세 시트) 구현 결정

- 대상: DESIGN.md 7.3(상세 시트), 7.7(내비 미설치 안내), 11.2 예외, 13장 D3
- 확인한 사실(브랜드 코드표, `[확인 필요]` 해소): 오피넷 공식 무료 API 안내의 반환값 표 `POLL_DIV_CD`(응답 XML 예시의 태그는 `POLL_DIV_CO`로 표와 불일치하나 앱은 서버가 준 `brand` 문자열만 쓴다). 출처 두 곳, 같은 표: https://www.opinet.co.kr/user/custapi/openApiInfoDtl.do?apiId=3 (aroundAll.do), https://www.opinet.co.kr/user/custapi/openApiInfoDtl.do?apiId=1 (detailById.do). 표: `SKE` SK에너지, `GSC` GS칼텍스, `HDO` 현대오일뱅크, `SOL` S-OIL, `RTE` 자영알뜰, `RTX` 고속도로알뜰, `NHO` 농협알뜰, `ETC` 자가상표, `E1G` E1, `SKG` SK가스. fixture에서 본 코드는 `GSC, HDO, SKE, SOL`(모두 표에 있음).
- 결정:
  - `brandName(code)`(result_logic, 11.2 예외)가 위 10개만 한글 이름으로 바꾸고, 표에 없는 코드·빈 값은 null이라 표시하지 않는다(뒤의 " · "도 같이 뺀다). 홈·결과 목록·상세 시트 모두 적용.
  - 내비 미설치: `NaviService.launch`는 미설치면 스토어를 열지 않고 `NaviOutcome.notInstalled`를 돌려준다. 스토어는 `NaviService.openStore`가 연다. `runNavi`가 `notInstalled`일 때 7.7의 안내 시트("{내비}가 설치되어 있지 않아요" / `스토어에서 설치` / `다른 내비로 열기`)를 먼저 띄우고, 사용자가 고르면 스토어를 연다(열지 못하면 "앱을 열지 못했어요"). 결과·상세 시트·홈 어디서든 `runNavi`를 거치므로 한 곳에서 처리된다. 실행을 기다리는 동안 다른 내비 버튼이 다시 눌려도 무시한다(`runNavi` 진행 중 표시).
  - 상세 시트를 홈에서 열면(`destination == null`) 우회 문장 대신 "왕복 약 N"(7.2).
  - 주소 복사 알림: 시트가 스낵바를 가려(에뮬레이터에서 확인) 줄 오른쪽 아이콘 자리에 "복사했어요"를 2초간 글자로 보인다. DESIGN 7.3에 반영. 시트의 오류 문장은 `e.toString()` 대신 고정 문장 "상세 정보를 불러오지 못했어요"(DESIGN 9).
  - 시안과 다른 곳: 시안의 우회 문장은 "원래 경로 대비 +350m · 약 1분"이지만 앱은 SPEC 8.1 문구("우회 +350m · 1분")를 쓴다. 시안의 브랜드와 세차 줄은 그대로(두 줄).
  - 시트가 쓰는 "세차 · 품질인증"은 후보(`Candidate`)의 `hasCarwash`·`isKpetro`가 true일 때만 쓴다(DECISIONS 2026-11-20 UX 검토).
- 검토(spec-reviewer): 높음 0. 중간 2(안내 시트 → 다른 내비 시트 경로에서 진행 표시가 일찍 풀림 → 기다리지 않고 넘기도록 수정, 중복 탭·스토어 실패 테스트 추가), 낮음(DESIGN 11.2 예외에 `extrasText` 추가, TMAP 조사·시트 오류 테스트 추가 반영, 점선 길이 상수는 토큰 대상이 아니라 유지).
- SPEC 수정 여부: 불필요.

## 2026-11-21 디자인 D3(홈) 구현 결정

- 대상: DESIGN.md 7.2(홈), 8.2, 11.2, 13장 D3
- 확인한 사실: 홈 주변 목록 후보의 `detourM`은 서버가 SPEC 6.4(직선 x 2 x 1.4)로 준 값이고 `detourVerified`는 false, `detourS`는 null이다(에뮬레이터 실응답: "왕복 약 6.5km"). 시트(`station_sheet.dart`)는 우회 문장을 아직 보이지 않는다.
- 결정:
  - 홈의 우회 문구는 `roundTripText()`(result_logic, DESIGN 11.2가 허용한 예외)로 "왕복 약 6.5km". `CandidateCard(roundTrip: true)`가 줄 전체 `inkSub`, 거리만 800으로 그린다. 값은 그대로다.
  - 순위 숫자는 `CandidateCard(rank:)`로 행 왼쪽에. 1위에 "최적 가성비" 딱지가 가격 위에 붙으면 순위 숫자도 딱지 높이(글자 크기 따라 계산)만큼 내려 가격 줄에 맞춘다. 시안은 딱지 줄에 맞췄지만 두 숫자가 같은 줄에 읽히게 하려고 바꿨다.
  - 위치 권한 안내·오류·빈 목록은 8.2 형식(왼쪽 정렬, 아이콘 없음). 안내 문구가 제목(`title`) 크기라 홈 제목("주변 3km 추천 TOP 5")과 같은 크기로 이어진다. 문구는 기존 것 유지(SPEC·테스트)라 크기만 8.2를 따른다. 거슬리면 상세 시트 이후에 다시 본다.
  - 최근 목적지 칩의 아이콘 제거, 칩 한 줄 가로 스크롤은 7.2대로. 칩 길게 누르기(집·회사 재설정)는 그대로.
  - 상세 시트를 홈에서 열었을 때의 "왕복" 문구(7.2)는 시트에 우회 문장이 생기는 상세 시트 단계(7.3)에서 한다.
  - 홈 목록의 브랜드는 아직 오피넷 코드(`SOL` 등)다. 한글 이름은 7.3 코드표를 확인하는 상세 시트 단계에서 같이 적용한다.
- 검토(spec-reviewer): 높음 0. 중간 1(홈에서 연 시트의 왕복 문구 → 상세 시트 세션으로 이월), 낮음 2(테스트가 5위까지 검증하지 않음 → 반영). 낮은 지적 하나는 홈 제목: 앱은 DECISIONS 2026-11-20 "입력·문구 단순화"대로 "추천 TOP 5"인데 SPEC 8.1 홈 줄(`SPEC.md`·`docs/SPEC.md` 190행)에는 아직 "순이득 TOP 5"가 남아 있다. 결정은 앞선 기록이 맞으므로 앱은 그대로 두고, SPEC 문구 동기화는 사용자 확인 사항으로 남긴다.
- SPEC 수정 여부: 불필요(위 불일치만 사용자 확인 대기).

## 2026-11-21 디자인 D2(결과 화면): 절약 문구 제거에 맞춘 DESIGN.md 해석

- 대상: DESIGN.md 4.2(질문 2), 5.2(`figureXL`·`figureL` 용도), 6장(두 숫자), 7.1(결과 화면), 10장(추정 표시), 13장 D2 완료 기준
- 확인한 사실: SPEC 8.1의 4번(현재)은 "절약 금액 문구는 화면에 쓰지 않는다", "세차·품질인증 필터는 없다", 우회 문구 "우회 +350m · 1분"(미검증 "우회 약 +350m")이다. 계산 기준 한 줄도 SPEC에 없다. DECISIONS 2026-11-20 "입력·문구 단순화"가 DESIGN.md 6.1·7.1(계산 기준 한 줄, 필터)과 어긋난다고 적고 디자인 단계에서 고치라고 했다. DESIGN.md·시안은 그 전 기준(절약 금액이 가장 큰 숫자)으로 남아 있었다. CLAUDE.md상 SPEC이 무엇을 만들지의 기준이고, DESIGN.md는 "SPEC과 DECISIONS에 정해진 문구는 바꾸지 않는다", "기능이 늘거나 줄지 않는다"고 한다.
- 결정(SPEC 우선, DESIGN.md 안의 규칙으로 메움):
  - 두 숫자는 **가격**과 **우회 거리**다. DESIGN 6.1의 "큰 숫자를 만들지 않을 때 가장 큰 글자는 가격이 된다"와 3.2의 "가장 큰 글자는 돈"을 따른다. 가격이 절약 금액이 있던 자리(후보의 왼쪽 위)로 옮겨 가고, 크기도 그 자리의 것을 물려받는다(1위 상자 `figureXL`, 행 `figureL`). 우회 문장은 가격 바로 아래 줄에 붙인다(6.2). 주유소명(800)·브랜드·갱신 시각은 그 아래로 내린다. 7.1의 "비교 숫자는 모든 후보에서 같은 자리"가 그대로 지켜진다.
  - `gain`(초록)은 결과 화면에서 쓰지 않는다(절약 금액이 없다). 토큰은 남겨 둔다.
  - 계산 기준 한 줄과 `변경`, 세차·품질인증 필터 칩, 정렬과 필터 사이 세로선, "가격 차이가 크지 않아요" 안내는 만들지 않는다. 정렬 3개(추천순·최저가순·최소 우회순)만 글자 줄로 둔다.
  - 우회 문장은 SPEC 문구 그대로 쓰고 거리만 800 굵기로 한다. 미검증은 줄 전체 `inkSub`. SPEC 문구에 "추정"이라는 글자가 없어서 DESIGN 10장의 "추정은 '추정'이라는 글자가 항상 같이"는 "약"이라는 글자로 대신한다(문구는 SPEC이 정한다).
  - 1위 상자 조건(서버 1위이고 순이득 양수, 정렬이 추천순일 때만), 채워진 버튼은 맨 위 후보 하나, 2위 이하 테두리 버튼, `다른 내비` 글자 버튼은 7.1 그대로다.
  - 13장 D2 완료 기준의 "2위의 절약 금액"은 "2위의 가격"으로 읽는다. 4.2 질문 2는 "얼마에 넣고, 얼마 돌아가는지"로 읽는다.
  - 브랜드 한글 이름(7.3)은 상세 시트 단계(D3)에서 코드표를 확인할 때 결과 목록에도 같이 적용한다. D2에서는 브랜드 코드를 그대로 둔다.
- 사용자 확인: 위 해석(가격을 가장 큰 숫자로)이 의도와 맞는지 D2 스크린샷으로 확인받는다. 절약 금액을 다시 보이게 하려면 SPEC 8.1부터 바꿔야 한다.
- SPEC 수정 여부: 불필요. DESIGN.md 4.2·5.2·6·7.1·13장을 이 결정에 맞게 고쳤다.

## 2026-11-21 디자인 D1(토대) 구현 결정

- 대상: DESIGN.md 5.2(글꼴 `[확인 필요]`), 11장, 13장 D1
- 확인한 사실:
  - 글꼴 파일: 공식 릴리스 v1.0.3(https://github.com/wanteddev/wanted-sans/releases/tag/v1.0.3)의 `WantedSans-1.0.3.zip`(21.7MB)에서 정적 TTF를 쓴다. `WantedSansStd`(1.7MB)는 한글 글리프가 0개(라틴 807자)라 쓸 수 없다. `WantedSans-Regular.ttf` 2,401,736바이트, `WantedSans-ExtraBold.ttf` 2,344,992바이트(합 약 4.7MB). 두 파일 모두 한글 11,172자와 `tnum` 기능을 갖고, `tnum`을 켜면 숫자 0~9 폭이 같다(Regular 1280, ExtraBold 1387 유닛, fontTools로 hmtx·GSUB 확인). 가변 글꼴(4.7MB 한 파일)은 이득이 없어 쓰지 않았다. 라이선스 `OFL.txt`(공식 저장소 main)를 `app/assets/fonts/`에 두고 pubspec assets로 앱에 포함한다.
  - Flutter에서 고정폭 숫자 동작: `TextPainter`로 `1111`·`0000`, `1,111원`·`8,888원`의 폭이 같고, `fontFeatures`를 끄면 달라짐을 `test/design_test.dart`에서 확인.
  - 테스트 환경(`flutter test`)은 pubspec 글꼴을 읽지 않고 모든 글자를 같은 폭의 대체 글꼴로 그린다. 그래서 위젯 테스트의 글자 폭·overflow 검사는 실제 글꼴과 다를 수 있다. 글꼴 관련 검사는 파일을 `FontLoader`로 직접 읽어 한다. D2의 "글자 1.3배 overflow" 테스트도 같은 이유로 실제 글꼴을 읽어서 해야 한다.
- 결정:
  - `tokens.dart`(색·간격·반경·선·크기·글꼴·글자 스타일), `theme.dart`(`buildAppTheme`, `fromSeed` 없음)를 만들고 앱을 `themeMode: ThemeMode.light`로 고정했다(`darkTheme` 없음).
  - `ColorScheme`의 선택 색(`secondaryContainer`)을 `ink`/`paper`로 정해, 기존 `ChoiceChip`·`SegmentedButton` 선택 상태가 먹색 바탕 흰 글자가 된다. D2에서 밑줄 탭·글자 정렬로 바꾼다.
  - `widgets.dart`: `BigButton`(모양은 테마), `InfoBanner`(warn 세로선, 아이콘 인자 제거), `ErrorRetry`(왼쪽 정렬·아이콘 없음), `CardSkeleton`(1위 상자 + 행 배치, 투명도 1.2초 주기, 모션 줄이기면 정지, `boxFirst` 인자 추가), `ChoiceTiles`(라디오 대신 선택 행, 기본 높이 64).
  - 화면 코드의 직접 값(`BorderRadius.circular(28/12)`)을 토큰으로 바꿨다. 이후 `lib/features/`에 `Color(0x`·`fontSize:`·`BorderRadius.circular(`가 나오면 `design_test.dart`가 실패한다.
  - D1에서 하지 않은 것(DESIGN.md 13장 기준 D2·D3 범위): 1위 상자·두 숫자·밑줄 탭·정렬 줄(결과 화면), 홈·시트·검색·온보딩·설정의 배치, `LocationHelp`의 아이콘 제거, 위젯 테스트 중 "1위만 상자 모양"과 "글자 1.3배 overflow"(11.3).
- SPEC 수정 여부: 불필요.

## 2026-11-20 입력·문구 단순화 (주유량·연비, 절약 문구, 필터 제거)

- 대상: SPEC 8.1(온보딩, 결과 카드, 필터, 설정), 6.2 끝(필터)
- 확인한 사실: 순이득 계산은 주유량·연비가 필요하지만 기본값(40L, 12km/L, SPEC 6.1)으로 계산된다. 세차·품질인증은 오피넷 상세 `CAR_WASH_YN`, `KPETRO_YN`(주유소 신고값)이고 상세를 받은 주유소에만 값이 있어 필터를 켜면 정상 주유소도 빠진다. 정확도는 검증하지 못했다.
- 결정(사용자 요청):
  - 온보딩은 3단계(내비 → 유종 → 위치 권한). 설정에서도 주유량·연비 입력을 없앤다. 서버 호출은 기존 저장값(기본 40L)을 계속 보내고 연비는 생략해 서버 기본값을 쓴다. 모델·저장소 필드는 남겨 둔다(되돌리기 쉽게).
  - 카드에서 "경로상 중간값 대비 약 N원 절약"을 없앤다. 가격과 "우회 +350m · 1분"만 보인다. 순위는 서버의 순이득 순서 그대로이고 "최적 가성비" 배지는 유지한다.
  - 정렬 칩 이름 "순이득순" → "추천순", 홈 제목 "주변 3km 추천 TOP 5". 세차·품질인증 필터와 "가격 차이가 크지 않아요" 배너를 없앤다.
  - 오피넷 출처 문구는 이용 조건(SPEC 4)이라 유지한다.
- 영향: `DESIGN.md`의 6.1(절약 금액을 가장 크게), 7.1(계산 기준 한 줄, 필터), 7.4(온보딩), 7.6(설정)이 이 결정과 어긋난다. 디자인 단계(D1~)에서 고쳐야 한다.
- SPEC 수정 여부: 8.1, 6.2를 고쳤다(`SPEC.md`, `docs/SPEC.md`).

## 2026-11-20 UX 검토 항목 결정

- 대상: SPEC 8.1(홈, 상세 시트, 설정, 온보딩), 8.2(미설치), DESIGN.md 14장
- 확인한 사실: 사용자가 남은 항목의 판단을 맡겼다("알아서 판단해서 진행"). 근거는 UX 검토(코드 `navi_service.dart`, `home_screen.dart`, `settings_screen.dart`, `result_logic.dart`).
- 결정:
  - 홈 주변 목록의 우회 문구를 "약 +6.5km 추정"에서 "왕복 약 6.5km"로 바꾼다. 값(SPEC 6.4)은 그대로다. 목적지가 없는 화면에서 "우회"는 뜻이 통하지 않는다.
  - 내비 미설치 시 바로 스토어를 열지 않고 바텀시트로 먼저 묻는다(DESIGN.md 7.7). 지금은 안내 문구가 앱을 떠난 뒤에 떠서 보이지 않는다. `NaviService`/`runNavi` 동작이 바뀌므로 `navi_test.dart`도 같이 고친다.
  - 상세 시트에 세차·품질인증을 true일 때만 글자로 보여준다. 필터는 있는데 표시가 없었다.
  - 설정 화면에 집·회사 다시 설정 항목을 둔다. 홈 칩 길게 누르기는 유지.
  - 온보딩은 4단계를 유지한다.
  - 결과 목록 2위 이하의 주 버튼은 테두리 버튼으로 낮춘다(높이 56dp 유지).
  - 주유소 브랜드는 오피넷 코드 대신 한글 이름으로 표시한다. 코드표는 구현 전에 오피넷 공식 문서로 확인하고(`[확인 필요]`), 표에 없는 코드는 표시하지 않는다.
  - 결과 화면은 로딩 중에도 정렬·필터 줄을 보여준다(비활성). 설정에 앱 버전 줄은 넣지 않는다.
  - 위 항목의 구현은 디자인 D2·D3에서 한다. 로직·내비 파일을 고치는 것은 이 목록에 있는 것만 허용한다(DESIGN.md 11.2의 예외).
- SPEC 수정 여부: 8.1의 5번(세차·품질인증), 6번(집·회사 다시 설정), 8.2(미설치 시 먼저 알림)를 고쳤다(`SPEC.md`, `docs/SPEC.md`).

## 2026-11-20 결과 화면에 계산 기준 한 줄 추가

> 취소됨: 뒤이은 "입력·문구 단순화"(2026-11-20)로 절약 금액을 화면에서 빼면서 SPEC 8.1에서도 빠졌고, 만들지 않는다(DECISIONS 2026-11-21 D2).

- 대상: SPEC 8.1 결과 화면
- 확인한 사실: 결과 화면의 "약 N원 절약"이 몇 리터 기준인지, 중간값이 얼마인지 화면에 없었다(UX 검토). 유종·주유량은 앱 설정에, 중간값은 응답의 `baseline_price`에 이미 있어 서버 변경이 없다.
- 결정(사용자 승인): 결과 화면 상단에 "휘발유 40L 기준 · 중간값 1,680원/L"과 `변경`(설정 화면으로 이동)을 둔다. 금액 기준이면 "60,000원 기준", `baseline_price`가 null이면 중간값 부분을 뺀다. 구현은 디자인 D2에서 한다(DESIGN.md 7.1).
- SPEC 수정 여부: 8.1의 4번에 "계산 기준 한 줄"을 추가했다(`SPEC.md`, `docs/SPEC.md`).

## 2026-11-20 디자인 기획서 추가 (사용자 확인 대기)

- 대상: SPEC 8.1(화면), 10장(마일스톤). SPEC에 없는 작업이다.
- 확인한 사실: M3 UI는 Material 3 기본값(`ColorScheme.fromSeed`, 기본 `Card`·`Chip`·`RadioListTile`, 글꼴 미지정)이다. 사용자가 출시 전 디자인 적용과 "AI스럽지 않은" 구현을 요청했다.
- 결정: `docs/DESIGN.md`를 디자인의 기준 문서로 둔다. 기능·화면 구성·SPEC 문구는 바꾸지 않고 보이는 방식만 정한다. 구현은 아직 시작하지 않았다.
  - 확정(2026-11-20 사용자 승인): "가격 표지판·도로 표지" 방향과 먹색 + 초록 + 노랑 팔레트.
  - 확정(2026-11-20): 글꼴은 Wanted Sans(사용자가 선택을 맡김). 라이선스 SIL OFL 1.1(https://github.com/wanteddev/wanted-sans, "글꼴 단독 판매 및 글꼴 라이선스 변경을 제외한 모든 상업적 행위 및 수정, 재배포가 가능"), 고정폭 숫자는 jsDelivr 웹폰트로 `font-variant-numeric: tabular-nums`에서 `1111`·`0000`·`8888`의 폭이 같음을 브라우저에서 측정. 앱에 넣을 파일의 크기와 Flutter에서의 동작은 D1에서 확인(`[확인 필요]`).
  - 확정(2026-11-20 사용자 결정): 다크 모드는 출시 범위에 넣지 않는다. 라이트 테마로 고정한다.
  - 확정(2026-11-20 사용자 의견): 후보 행의 작은 경로 그림(우회 도식)은 뜻이 전달되지 않아 뺐다. 절약 금액과 우회 거리 두 숫자를 굵게 짝지어 보여주는 것으로 대체(DESIGN.md 6장).
  - 나머지 14장 항목은 위 "UX 검토 항목 결정"에서 모두 정했다.
  - 확정(2026-11-20 사용자 결정): 디자인은 마일스톤과 따로 진행한다(D1~D4). 절차는 `.claude/commands/design.md`(`/design D1`), 사람용 순서는 `docs/DESIGN_WORKFLOW.md`, 시안은 `docs/design-refs/mockup.html`. 시작은 M4 커밋 뒤(같은 파일을 고친다), M5는 D3 뒤를 권장.
- SPEC 수정 여부: 불필요(10장 표에 넣지 않는다).

## 2026-11-20 M4 내비 연동 구현 결정

- 대상: SPEC 8.2, 10장 M4
- 확인한 사실:
  - 카카오내비 SDK `kakao_flutter_sdk_navi` 2.1.0(공식 문서 developers.kakao.com/docs/ko/kakaonavi/flutter와 패키지 소스). `NaviApi.instance.isKakaoNaviInstalled()`, `navigate(destination, viaList(최대 3개), option)`, `Location(name, x=경도, y=위도 문자열)`. `NaviOption.coordType` 기본값이 KATEC(소스 주석)이라 WGS84를 명시해야 한다. 미설치 안내 페이지는 `NaviApi.webNaviInstall`(https://kakaonavi.kakao.com/launch/index.do).
  - 카카오내비 SDK의 Android 설치 확인용 `<queries>`(`com.locnall.KimGiSa`)는 SDK(common) 매니페스트가 선언해 병합된다. iOS는 `LSApplicationQueriesSchemes`에 `kakaonavi-sdk`가 필요하다(공식 문서). 카카오 로그인을 쓰지 않으므로 `CFBundleURLTypes`의 `kakao{앱키}` 스킴은 넣지 않았다.
  - 네이버지도 `nmap://route/car`: 출발지(slat/slng/sname)는 선택이고 생략하면 현위치, 도착지 `dlat/dlng` 필수, 이름은 URL 인코딩(예시는 `%20`), `appname`(문서 표에는 필수로 적힘)에 앱 식별자를 넣는다.
  - TMAP 스토어 주소: Play `com.skt.tmap.ku`, App Store `id431589174`(앱스토어 페이지에서 "TMAP MOBILITY" 앱임을 확인, Play 페이지도 같은 앱 제목). 네이버지도는 M0 기록대로 `com.nhn.android.nmap`, `id311867728`.
  - 에뮬레이터(API 37, 내비 3종 모두 미설치)에서 결과 카드의 `네이버지도로 경유지 안내`를 눌러 Play Store(`com.android.vending`)가 열리는 것을 확인했다. 에뮬레이터 Play Store가 로그인 전이라 앱 상세 페이지까지는 못 봤다.
- 결정:
  - 범위: `lib/navi/`에 `NaviLauncher`(SPEC 인터페이스)와 3사 구현, 실행·폴백을 묶은 `NaviService`. 결과 카드의 주 버튼·`다른 내비`(주력 내비를 뺀 선택 시트)·상세 시트의 두 버튼을 연결했다. M3의 "아직 연결되지 않았어요" 안내는 없앴다.
  - 경유지 규칙: 목적지가 있고 내비가 경유지를 지원하면(카카오·네이버) [현위치 → 주유소(경유) → 목적지], 아니면(TMAP, 또는 홈 주변 모드처럼 목적지가 없을 때) 주유소를 목적지로 연다. TMAP 런처에 경유지가 들어오면 예외로 막는다(조용히 무시하면 엉뚱한 경로가 되기 때문).
  - 설치 확인: 카카오는 SDK, TMAP·네이버는 `url_launcher`의 `canLaunchUrl`(`tmap://`, `nmap://`). Android는 `<queries>`에 두 스킴의 VIEW intent, iOS는 `LSApplicationQueriesSchemes`에 `kakaonavi-sdk`, `tmap`, `nmap`을 선언했다.
  - 미설치: 스토어를 연다(Android `market://details?id=…`, iOS App Store https 링크, 카카오내비는 SDK의 설치 안내 페이지). 열지 못하면 "앱을 열지 못했어요" 안내.
  - 카카오 네이티브 앱 키는 `--dart-define-from-file=dart_defines.json`의 `KAKAO_NATIVE_APP_KEY`로 넣는다. `app/dart_defines.json`은 `.gitignore`에 넣었고 `dart_defines.example.json`만 커밋한다. 키가 없으면 SDK를 초기화하지 않고, 카카오내비를 누르면 "앱을 열지 못했어요"를 보여준다(키 없이 스토어로 보내지 않는다).
  - 네이버 URL의 공백은 `%20`으로 직접 인코딩한다(Dart `Uri.queryParameters`는 `+`로 인코딩하는데 iOS에서 공백으로 풀리지 않을 수 있다).
  - 의존성 추가: `kakao_flutter_sdk_navi`(SDK 필수, SPEC 8.2), `url_launcher`(TMAP·네이버 설치 확인과 실행, 스토어 이동).
  - 카카오 디벨로퍼스 등록(2026-11-20, 사용자 승인): oil-pick 앱(ID 1658240)의 기본 네이티브 앱 키에 Android 패키지명 `com.oilpick.oilpick`, 디버그 키스토어 키 해시(`~/.android/debug.keystore`에서 추출), iOS 번들 ID `com.oilpick.oilpick`를 저장하고 다시 열어 반영을 확인했다. 릴리스 서명 키 해시는 M6에서 추가 등록한다. 앱 키는 `app/dart_defines.json`(gitignore)에 넣었다.
  - 카카오 키를 넣은 디버그 APK로 에뮬레이터(카카오내비 미설치)에서 카카오내비 주 버튼을 누르면 SDK 설치 확인이 "미설치"로 나와 설치 안내 페이지가 브라우저로 열리는 것을 확인했다. 설치된 기기에서의 실행은 미확인.
  - 실기기 결과(OS·앱 버전)는 아직 없다. 사용자가 확인 후 PROGRESS에 적는다.
  - 검토(spec-reviewer) 반영: (중간) TMAP URL은 두 플랫폼 모두 `goalx/goaly/goalname`을 쓴다. M0 실기기 확인은 기기 OS를 기록하지 않았고, 커뮤니티 글에는 iOS가 `rGoName/rGoX/rGoY`로 나온다(비공식). iOS 실기기에서 TMAP이 열리지 않으면 플랫폼별로 나눈다 → iOS 확인 필수 항목. (낮음) 키가 없을 때 "앱을 열지 못했어요"가 설치 문제처럼 보일 수 있으나, 개발 중 키 누락을 스토어 이동으로 숨기지 않으려는 의도라 유지한다. 배포 빌드(M6)에 `dart_defines.json`이 들어가는지 확인한다. (낮음) 자동 테스트는 `canLaunchUrl`·`launchUrl`·카카오 SDK의 실제 동작과 플랫폼 선언 유효성을 검증하지 못한다 → 실기기 확인 몫.
- SPEC 수정 여부: 불필요.

## 2026-11-20 M3 앱 UI 구현 결정

- 대상: SPEC 8.1, 8.2~8.4(범위 경계), 10장 M3
- 확인한 사실:
  - Flutter 3.50.0 템플릿은 Material 위젯을 `package:material_ui/material_ui.dart`로 가져온다(`flutter create` 결과 그대로). 앱도 이 import를 쓴다.
  - Windows 사용자 폴더가 한글이라 기본 pub 캐시(사용자 폴더의 `AppData/Local/Pub/Cache`)에서 `flutter test`가 셰이더 컴파일(impellerc) 단계에서 SIGSEGV로 죽는다(`ink_sparkle.frag`, "경로에 ASCII가 아닌 문자" 경고). 환경변수 `PUB_CACHE=C:/src/pub-cache`(ASCII 경로)를 주면 통과한다. 앞서 AVD 경로 문제(PROGRESS)와 같은 원인이다. 이 세션에서는 명령마다 환경변수를 줬고, 영구 설정은 사용자가 한다(PROGRESS 참고).
  - Riverpod 3은 실패한 Provider를 기본으로 자동 재시도한다. 앱은 `ProviderScope(retry: (_, _) => null)`로 끈다(재시도는 사용자가 버튼으로 한다).
- 결정:
  - 범위: 8.1의 여섯 화면(온보딩, 홈, 검색, 결과, 상세 바텀시트, 설정)만 만든다. 내비 실행(8.2, M4), 광고(8.3, M5), 광고 제거 구매·복원(8.4, M5), 약관·개인정보처리방침(M6)은 만들지 않는다. 결과 카드와 상세 시트의 내비 버튼은 문구와 배치만 두고 눌렀을 때 "내비 실행은 아직 연결되지 않았어요"를 보여준다. `lib/navi/`는 M4에서 만든다. 설정 화면의 구매·복원·약관 항목도 M5·M6에서 추가한다(M3에서는 오피넷 출처만).
  - 의존성: `flutter_riverpod`, `dio`, `shared_preferences`(설정·즐겨찾기·최근·설치 ID), `geolocator`(위치). 클립보드는 `flutter/services.dart`.
  - 설치 ID는 앱이 처음 실행될 때 무작위 32자리 16진수로 만들어 기기에 저장하고 `X-Install-Id`로 보낸다.
  - 백엔드 주소는 `--dart-define=API_BASE_URL`(기본 `http://10.0.2.2:8000`, 에뮬레이터에서 호스트 PC). 디버그 빌드만 http 허용(`android/app/src/debug/AndroidManifest.xml`의 `usesCleartextTraffic`). 릴리스는 https 배포 주소가 정해질 때 설정한다(M6).
  - 유종 선택은 휘발유·경유·고급휘발유 3종(서버가 받는 lpg는 MVP 범위 밖이라 UI에 없음). 상세 시트의 가격 목록은 서버가 준 유종을 그대로 보여준다(LPG 포함).
  - 주유량은 리터 또는 금액 중 하나로 저장하고 서버에는 `liters` 또는 `amount_krw` 중 하나만 보낸다. 연비를 건너뛰면 `kmpl`을 보내지 않아 서버 기본값(12)을 쓴다. 주유량을 건너뛰면 40L.
  - 경로 옵션 탭 2개는 서버 `priority`(`recommend` | `distance`)에 대응한다("추천 경로", "최단 거리"). 탭을 처음 열 때만 서버를 호출하고, 같은 방문 안에서 다시 오면 받은 결과를 쓴다(방문마다 nonce). 정렬(순이득·최저가·최소 우회)과 필터(세차·품질인증)는 받은 목록을 앱에서만 다시 배열한다. 셀프 필터는 UI에서 숨긴다(SPEC 5.2).
  - 필터는 값이 true인 후보만 통과시킨다. 세차·품질인증 값이 null(모름)인 후보는 필터를 켜면 빠진다.
  - "최적 가성비" 배지는 서버 순위 1위이고 순이득이 양수인 후보에만 붙인다. 최저가순 등으로 순서가 바뀌어도 그 후보 카드에 계속 붙는다. 기준가가 없거나(후보 3개 미만) 순이득이 0 이하면 배지가 없다.
  - "경로상 주유소 가격 차이가 크지 않아요"는 후보가 있고 모든 후보의 순이득이 값이 있으면서 0 이하일 때만 보인다. 순이득이 null(기준가 없음)이면 판단할 수 없어 보이지 않는다.
  - 절약 문구는 순이득 기준이다. 0이면 "경로상 중간값과 비슷해요", 음수면 "경로상 중간값보다 약 N원 더 들어요"(SPEC에 없는 경우의 문구).
  - 우회 시간은 분으로 반올림하고 30초 미만이면 "1분 미만". 미검증(`detour_s` null)은 "약 +350m 추정".
  - 홈 주변 목록은 서버 순서(순이득 내림차순) 상위 5개. 카드는 내비 버튼 없이 탭하면 상세 시트(주유소만 안내 버튼만)를 연다.
  - 즐겨찾기 칩: "집", "회사"(미설정이면 "집 설정"/"회사 설정", 설정되면 탭 = 그 장소로 검색, 길게 누름 = 다시 설정)와 최근 목적지 5개. 모두 기기에만 저장한다.
  - TMAP은 경유지를 넘길 수 없어 버튼 문구가 "TMAP으로 주유소만 안내"이고 "경유지 안내" 버튼이 없다(DECISIONS 2026-11-19, SPEC 8.2). 상세 시트에서도 경유지 버튼은 목적지가 있고 내비가 경유지를 지원할 때만 보인다.
  - 위치 권한이 없거나 위치 서비스가 꺼져 있으면 홈은 주변 목록 대신 안내와 버튼(권한 허용 / 설정 열기 / 다시 시도)을 보여주고, 결과 화면도 같다.
  - 위치는 `getCurrentPosition`(10초 제한)으로 읽고, 새 위치를 못 받으면 `getLastKnownPosition`으로 폴백한다. 에뮬레이터에서 안드로이드의 정지 상태 절전("stationary throttling")이 새 위치 전달을 막아 홈이 "현재 위치를 가져오지 못했어요"로 멈췄다(Google Maps로 위치를 한 번 깨운 뒤 마지막 위치로 해결). 실기기에서도 신호가 약할 때 같은 폴백이 쓰인다. 마지막 위치가 오래됐을 수 있다는 점은 M6 실주행에서 본다.
  - 위젯 테스트는 가짜 `OilPickApi`·`LocationService`로 흐름 전체(온보딩 → 홈 → 검색 → 결과 → 상세 → 설정)와 정렬·필터의 서버 재호출 0회를 검증한다. 실제 백엔드·에뮬레이터 확인은 사용자 몫이다.
- SPEC 수정 여부: 불필요.

## 2026-11-20 도시고속도로를 고속도로 구간으로 판정

- 대상: SPEC 6.2 2단계
- 확인한 사실:
  - `kakao_directions_expressway.json`(여의도→잠실)에서 강변북로 16.5km가 "강변북로"라는 이름으로만 오고, 이름 규칙으로는 일반 구간(800m)이 되어 경로에서 590~751m 떨어진 주유소 3곳이 후보에 들어왔다.
  - 서울시설공단 도시고속도로 관리 노선 12개(https://sisul.or.kr/open_content/main/introduce/business3.jsp): 올림픽대로, 동부간선도로, 강변북로, 서부간선도로, 언주로, 북부간선도로, 내부순환로, 국회대로, 양재대로, 고속국도제1호, 우면산로, 강남순환로. 분당수서로는 공단 교통정보의 자동차전용도로 노선에 있다.
- 결정(사용자 승인): `HIGHWAY_ROAD_NAMES`에 올림픽대로, 강변북로, 내부순환로, 북부간선도로, 동부간선도로, 강남순환로, 분당수서로를 넣어 고속도로 구간(150m)으로 판정한다.
  - 넣지 않은 것: 언주로·양재대로·국회대로·우면산로는 같은 이름의 일반 구간이 길다(예: `kakao_directions_waypoint.json`에 우면산로 5.5km). 서부간선도로는 지하도로 개통 뒤 지상 구간의 성격이 바뀌었는지 확인하지 못했다. 고속국도제1호는 "경부고속도로"로 이미 판정된다.
  - 카카오 응답에서 실제 이름을 확인한 것은 강변북로뿐이다. 나머지는 공식 노선명 기준이고, 카카오가 다른 이름(예: "올림픽대로(행주대교방향)")을 쓰더라도 부분 일치로 판정한다.
  - 테스트: `test_urban_expressway_is_highway`(단위), `test_urban_expressway_uses_highway_corridor`(통합).
- SPEC 수정 여부: 6.2 2단계를 고쳤다(`SPEC.md`, `docs/SPEC.md`).

## 2026-11-19 M2 구현 결정

- 대상: SPEC 6.2, 6.3, 6.4, 7
- 확인한 사실:
  - 카카오모빌리티 공식 문서(https://developers.kakaomobility.com/guide/navi-api/directions.html, reference.html, solution.html): `GET /v1/directions`의 `priority`는 `RECOMMEND|TIME|DISTANCE`(기본 RECOMMEND), `waypoints`는 최대 5개(`|` 구분). `result_code` 0=성공, 1=경로 없음, 101~107=출발·도착·경유지 주변 도로 없음/통제, 104=출발·도착 5m 이내. 쿼터 초과는 429(또는 400, 코드 -10).
  - 실호출 3건으로 fixture 추가(카카오 길찾기 무료 한도 10,000건/일 중 3건): `kakao_directions_urban.json`(서울시청→강남역, 10.7km, 도로명 세종대로·삼일대로·한남대로·강남대로 등), `kakao_directions_expressway.json`(여의도→잠실, 19.6km 중 강변북로 16.5km), `kakao_directions_same_point.json`(출발=도착). 마지막은 HTTP 200에 `routes[0]`이 `result_code=104`, `result_msg`만 있고 `summary`·`sections`가 없다.
  - 자동차전용도로: 강변북로는 도로명에 "고속도로"가 없어 일반 구간(800m 회랑)으로 판정된다. fixture 50곳 기준 강변북로 경로의 휘발유 후보 4곳이 경로에서 133~751m 떨어져 있었다. 강변북로에서 바로 들어갈 수 없는 주유소일 가능성이 높다. 실측 검증(상위 3개)이 이런 후보를 상한 초과로 걸러낼 수는 있지만, 미검증 후보는 추정값으로 남는다. → 2026-11-20 도시고속도로 이름 목록을 더하기로 결정(위 항목).
  - 카카오 로컬 공식 문서(https://developers.kakao.com/docs/ko/local/dev-guide): `GET https://dapi.kakao.com/v2/local/search/keyword.json`, `query`(필수), `x`(경도)·`y`(위도), `size` 1~15. SPEC의 최대 10건에 맞춰 `size=10`.
- 결정:
  - START_SKIP은 경로상 진행 거리(`ST_LineLocatePoint × 경로 길이`) 300m 미만을 뺀다(직선거리가 아님).
  - 후보 3개 미만: `baseline_price`, `gross_saving`, `net_saving`을 null로 낸다. 정렬은 내부 중앙값으로 계산한 순이득으로 한다. 리터 기준에서는 기준가가 어떤 값이든 순위가 같으므로 순서가 기준가에 좌우되지 않는다.
  - 기준가(중앙값)는 정수로 반올림해 계산과 표시에 같이 쓴다. 금액·우회 거리도 0.5 올림으로 반올림한다.
  - 정렬의 "순이득 동률"은 반올림한 원 단위 순이득이 같을 때다(SPEC 6.3 `round`). 동률이면 우회 거리 오름차순, 그다음 주유소 ID.
  - 추정 우회로 미리 탈락시키지 않는다. 상한 초과 탈락은 실측 검증에서만 한다(SPEC 6.2 6단계).
  - 미검증 후보의 `detour_s`는 null(추정 시간 공식이 SPEC에 없음). 주변 모드도 같다.
  - `degraded: "no_route"`이면 `route`는 null.
  - 검증 보충: 첫 묶음(상위 3개)에서 상한 초과로 k개가 빠지면 다음 순위 min(k, 2)개를 한 번 더 병렬 조회한다(합계 최대 5회, `MAX_VERIFY_CALLS`). 두 번째 묶음에서 빠진 후보는 보충하지 않는다.
  - 경유 조회가 일부만 실패해도 그 후보는 추정값으로 남기고 `degraded: "estimated_detour"`로 표시한다. 쿼터 차단(`QuotaExceeded`)도 실패와 같게 다룬다. 기본 경로가 쿼터 차단이면 `no_route` 폴백(SPEC 2 비용 원칙).
  - 요청 경로에서 카카오 호출은 재시도하지 않는다(시간 초과 5초). 재시도 규칙(SPEC 5.2)은 수집에만 적용한다.
  - `route-search` 요청에 선택 필드 `amount_krw`를 받는다(SPEC 6.3 금액 기준). `liters`와 같이 보내면 400. 둘 다 없으면 `DEFAULT_LITERS`, `kmpl`이 없으면 `DEFAULT_KMPL`.
  - 주변 모드 `radius_m`은 1000·3000·5000만 받는다(SPEC 6.4). 우회 계수(2, 1.4)는 constants에 둔다.
  - `/v1/stations/{id}`는 36시간 지난 가격도 갱신 시각과 함께 보여준다(검색이 아니므로). 응답에 `source_notice`를 넣는다.
  - 이벤트 props는 좌표·검색어 키(`lat, lng, lon, x, y, q, query, origin, destination, address` 등, 대소문자 무시, 중첩 포함)가 있으면 400. 크기는 2KB까지.
  - `X-Install-Id`가 없거나 64자를 넘으면 400(`missing_install_id`). 분당 20회 제한은 프로세스 메모리(Redis 없음)라 워커가 여럿이면 워커별로 센다. `/healthz`는 제외.
  - 로그: DB 엔진을 `hide_parameters=True`로 만들어 DB 오류 traceback에 SQL 파라미터(경로 WKT·좌표)가 실리지 않게 한다. uvicorn 접근 로그에서 쿼리 문자열과 클라이언트 주소를 지운다. 검증 오류 응답에 입력값을 되돌리지 않는다. 카카오 실패 로그에는 예외 종류와 HTTP 상태만 남긴다.
  - `/healthz`의 마지막 수집 시각은 `max(stations.updated_at)`.
  - `.env.example`에 `ADS_ENABLED`, `PURCHASE_ENABLED`(기본 false), `RUN_SCHEDULER`(API 프로세스에서 06:30 수집 실행, 기본 true)를 추가했다.
  - 통합 테스트용 `tests/fixtures/stations_50.json`은 M1 수집 데이터에서 두 경로 근처 44곳과 먼 곳 6곳을 뽑았다. 회랑 경계는 pyproj 투영 후 파이썬으로 따로 계산한 기대값과 비교한다.
- SPEC 수정 여부: 불필요(위 결정은 SPEC의 빈 곳을 채운 것). 자동차전용도로 판정은 사용자 답을 받은 뒤 6.2를 고친다.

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
- git 저장소는 `C:\src\oil-pick`(프로젝트 루트 `docs`의 상위)에 생성되어 있고 커밋은 아직 없다. `docs/.gitignore`가 `.env`를 제외함을 `git check-ignore`로 확인했다. 첫 커밋 전에 `git status`로 `.env`가 빠졌는지 다시 본다. → 2026-11-21 저장소 루트로 옮김(아래 "폴더 구조 정리").

## 미해결 `[확인 필요]` 목록

- [x] 카카오 로컬 키워드 검색 무료 한도 (SPEC 4): 100,000건/일, 실응답 fixture 확보
- [ ] TMAP 딥링크 실행의 무료 한도 적용 여부, 경유지 파라미터 (SPEC 4, 8.2): 목적지 링크만 실기기에서 동작, 경유지 방법은 찾지 못해 "주유소만 안내"로 동작(한도 적용 여부는 미확인)
- [x] 네이버지도 경유지 파라미터 (SPEC 4, 8.2): 문서와 실기기로 확인
- [x] 오피넷 상세 응답의 셀프 여부 필드 (SPEC 5.2): 없음, 셀프 필터는 UI에서 숨김
- [x] 카카오 길찾기 응답의 도로 종별 필드 (SPEC 6.2): 없음, 도로명으로 판정
- [ ] 카카오 길찾기 waypoints 과금 기준 (SPEC 6.2): 사용 가능은 확인, 과금은 카카오모빌리티 문의 필요(SPEC 11-3)

## 2026-11-21 D3 온보딩

- 대상: DESIGN.md 7.4, 시안 `mockup.html`의 온보딩 1·3·4단계
- 확인한 사실: SPEC 8.1과 코드의 온보딩은 3단계(내비 → 유종 → 위치 권한)이고 주유량·연비는 묻지 않는다. 7.4는 4칸 진행 막대와 주유량·연비 입력칸을 적고 있었다(2026-11-20 "입력·문구 단순화" 이전 내용).
- 결정: 7.4를 3단계·3칸 진행 막대로 고치고 입력칸 항목을 지웠다. 시안의 온보딩 3단계(주유량·연비)는 만들지 않으며 시안 4단계는 앱의 3단계에 해당한다(시안 파일은 그대로 둔다). "나중에"는 DESIGN 7.4의 "글자 버튼"대로 테두리 버튼에서 글자 버튼으로 바꿨다. 질문 줄바꿈은 시안의 강제 줄바꿈 없이 자연 줄바꿈이다. 문구·단계 순서·저장 동작은 그대로다.
- SPEC 수정 여부: 불필요.


## 2026-11-21 D3 설정

- 대상: DESIGN.md 7.6, 시안 `mockup.html`의 설정, SPEC 8.1 설정 항목
- 확인한 사실: 시안의 설정에는 "주유량·연비" 묶음과 "버전 1.0.0"이 있지만, 앞선 결정(2026-11-20 M3 후속, UX 검토)으로 주유량·연비는 없어졌고 버전 줄은 넣지 않기로 했다. 코드의 설정 화면에는 UX 검토에서 정한 "집·회사 다시 설정" 행이 아직 없었다.
- 결정: 7.6에서 입력칸 문장을 지우고 묶음 구성을 실제대로 고쳤다. 집·회사 행을 추가했다(`SettingsLinkRow`, 검색 화면의 집/회사 주소 설정으로 이동). "정보" 제목은 빼고 출처만 `caption`으로 둔다. 광고 제거 구매·복원·약관·개인정보처리방침은 M5·M6에서 같은 행 모양으로 넣는다(지금 만들지 않음). 시안과 다른 곳: 주유량·연비·버전 줄 없음, 집·회사 행 추가.
- SPEC 수정 여부: 불필요.

## 2026-11-21 D4 앱 아이콘·스플래시

- 대상: DESIGN.md 12장, 13장 D4
- 선택: 시안 A(경로에서 잠깐 벗어났다 돌아오는 선, `docs/design-refs/icon-a.svg`). **사용자가 D4 세션에서 시안 A~F를 보고 직접 A를 골랐다**(처음에는 메인 세션에 선택을 맡겼으나 실제 선택은 사용자가 했다. 2026-11-21 메인 세션이 기록을 정정). 근거: 앱의 핵심("경로에서 살짝 벗어나 들르는 주유")을 도형 하나로 말하고, 글자·숫자 없이 48px에서도 읽히며, 주유 앱의 흔한 모양(주유기·물방울·핀)과 겹치지 않는다. B(숫자판)는 48px에서 숫자가 뭉개지고, C(글자)는 국제 스토어에서 의미가 전달되지 않는다. 다른 시안 B~F(Gemini 개념 참고분 포함)는 `docs/design-refs/icon-*.svg`에 남겼다. 아이콘 원본의 최종 확정은 사람 몫이다(12장).
- 만드는 법: 새 의존성을 넣지 않고 `app/tool/make_brand_assets.py`(임시 설치 pillow·resvg-py)로 SVG에서 PNG를 만들어 플랫폼 폴더에 넣는다. 도형을 바꾸면 SVG를 고치고 스크립트를 다시 돌린다.
- Android: 적응형 아이콘(배경 `ink` 색, 전경 PNG, 단색 레이어 포함. 안전 영역 66dp 안), 모든 mipmap 밀도의 기본 아이콘, 스플래시는 `paper` 바탕 가운데 `mark` 도형(Android 12+는 `values-v31` 스플래시 API, 그 전은 `launch_background`). 앱이 라이트 고정이라 `values-night`를 지워 다크 설정에서도 스플래시가 `paper`로 같다(전에는 검정 창).
- iOS: AppIcon 전 크기(알파 없는 정사각형)와 LaunchImage를 교체하고 스토리보드 이미지 크기를 144로 맞췄다. 맥에서 빌드·확인하지 못했다.
- 결정 필요 없이 정한 것: 스플래시 도형은 DESIGN 12장 문구대로 `mark` 색이다. 흰 바탕에서 대비가 낮지만 굵은 도형이라 읽힌다(5.1 규칙 "바탕이나 굵은 선으로만"에 해당).
- SPEC 수정 여부: 불필요.

## 2026-11-21 폴더 구조 정리

- 대상: SPEC 3장의 폴더 구조
- 확인한 사실: 프로젝트 전체가 git 저장소 루트(`C:\src\oil-pick`)의 `docs/` 아래에 있었고, 문서는 `docs/docs/`에 있었다. 저장소에서 보면 SPEC 3장의 구조(`/backend`, `/app`, `/docs`, 루트의 `docker-compose.yml`·`.env.example`)보다 한 단계 깊었다. `SPEC.md`가 `docs/SPEC.md`와 `docs/docs/SPEC.md` 두 곳에 같은 내용으로 있었다. 종료 검사 훅은 `git status --porcelain`(경로가 저장소 루트 기준)의 경로가 `backend/`·`app/`로 시작하는지 보는데, 실제 경로는 `docs/backend/…`라서 변경을 감지하지 못하고 검사를 건너뛰고 있었다.
- 결정(사용자 요청): 프로젝트 루트를 저장소 루트로 올려 SPEC 3장 구조와 맞췄다. `docs/docs/*` → `docs/*`, 나머지(`.claude`, `app`, `backend`, `CLAUDE.md`, `docker-compose.yml`, `.env.example`, `.gitignore`) → 저장소 루트. 중복 `SPEC.md`는 `docs/SPEC.md` 하나만 남겼다. 저장소 루트에 `README.md`를 추가했다. 옮긴 뒤로 종료 검사 훅이 다시 동작한다.
- Docker: compose 프로젝트 이름이 폴더 이름(`docs`)을 따라가던 것을 `name: oilpick`으로 고정했다. 기존 볼륨 `docs_dbdata`의 데이터를 `oilpick_dbdata`로 복사했고(주유소 633곳 확인), `docs_dbdata`는 지우지 않고 남겨 두었다. 문제가 없으면 사용자가 `docker volume rm docs_dbdata`로 지운다.
- 옮긴 뒤 할 것: Claude Code는 저장소 루트(`C:\src\oil-pick`)에서 연다(이전에는 `docs/`에서 열었다). `backend/.venv`는 `python -m …` 방식이면 그대로 쓴다. 앱은 `flutter pub get`으로 생성 파일을 새 경로로 다시 만든다.
- SPEC 수정 여부: 불필요(SPEC 3장 구조에 맞춘 것).
