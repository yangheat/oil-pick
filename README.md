# 주유픽 (OilPick)

가는 길에 있는 주유소 중에서 **돌아가는 비용을 빼고도 가장 많이 아끼는 곳**을 골라, 쓰던 내비 앱에 경유지로 넘겨주는 iOS/Android 앱입니다.

반경 기반 최저가 앱은 반대 방향이거나, 싸지만 돌아가는 기름값이 더 드는 주유소를 보여줍니다. 주유픽은 경로를 기준으로 실제 우회 거리·시간과 순이득을 계산해 순위를 매깁니다.

- 출발지 → 목적지 경로 위의 주유소만 추천 (목적지가 없으면 현위치 주변 3km)
- 순이득 = 기준가 대비 절약액 − 우회에 드는 연료비
- 탭 한 번으로 카카오내비 · TMAP · 네이버지도에서 `[현위치 → 주유소(경유) → 목적지]` 안내 시작
- MVP 범위: 서울 시범 지역, 휘발유·경유. 회원가입·지도 화면 없음

> 유가정보 출처: 한국석유공사 오피넷

## 디자인 시안

`docs/design-refs/mockup.html`을 캡처한 초기 디자인 시안입니다. 실제 앱 화면이 아니며, 이후 결정으로 절약 금액 표시와 세차·품질인증 필터를 빼는 등 실제 앱과 다른 부분이 있습니다(`docs/DECISIONS.md` 참고).

![주유픽 디자인 시안](docs/design-refs/mockup.png)

## 구성

| 영역 | 기술 |
|---|---|
| 앱 | Flutter, Riverpod, dio |
| 백엔드 | Python 3.12, FastAPI, SQLAlchemy 2(async) + asyncpg, Alembic, APScheduler |
| DB | PostgreSQL 16 + PostGIS 3 (Docker) |
| 외부 API | 오피넷(유가·주유소), 카카오모빌리티 길찾기, 카카오 로컬(장소 검색) |

```
oil-pick/
├── app/                  Flutter 앱
│   ├── lib/              core · features · navi · ads · purchase
│   ├── test/
│   └── tool/             앱 아이콘·스플래시 생성 스크립트
├── backend/              FastAPI 서버
│   ├── app/              api · core · domain · adapters · jobs
│   ├── alembic/          DB 마이그레이션
│   ├── scripts/          벤치마크 등 보조 스크립트
│   └── tests/            unit · integration · fixtures(외부 API 실응답)
├── docs/                 기획·진행 문서
│   ├── SPEC.md           기획서 (무엇을 만들지의 기준)
│   ├── PROGRESS.md       현재 단계와 다음 할 일
│   ├── DECISIONS.md      SPEC과 다르게 정한 것, 검증 결과
│   ├── DESIGN.md         디자인 기획서
│   ├── WORKFLOW.md       Claude Code로 진행하는 순서
│   └── design-refs/      화면 시안(mockup.html), 아이콘 시안
├── .claude/              Claude Code 설정(명령, 훅, 에이전트)
├── CLAUDE.md             Claude Code 작업 규칙
├── docker-compose.yml    로컬 PostGIS
└── .env.example          환경변수 목록
```

## 준비물

- Docker Desktop
- Python 3.12
- Flutter 3.50 이상, Android Studio(에뮬레이터) 또는 Xcode
- API 키: 오피넷 일반 API 키, 카카오 REST API 키(백엔드), 카카오 네이티브 앱 키(앱, 카카오내비 연동)

## 실행 방법

아래 명령은 Windows PowerShell 기준입니다. 저장소 루트(`oil-pick/`)에서 시작합니다.

### 1. 환경변수

```powershell
Copy-Item .env.example .env
```

`.env`에 `OPINET_API_KEY`, `KAKAO_REST_API_KEY`를 채웁니다. 나머지 기본값은 로컬 개발용으로 그대로 써도 됩니다. `.env`는 커밋하지 않습니다.

| 변수 | 설명 |
|---|---|
| `DATABASE_URL` | 기본값은 docker-compose의 로컬 DB |
| `PRICE_SOURCE` | `general`(일반 API) 또는 `premium`(제휴 API) |
| `ADS_ENABLED`, `PURCHASE_ENABLED` | 광고·광고 제거 구매 노출 여부. 앱이 `/v1/config`로 받아 씁니다 |
| `RUN_SCHEDULER` | `true`면 API 프로세스가 매일 06:30 가격을 수집합니다 |

### 2. DB

```powershell
docker compose up -d db
```

### 3. 백엔드

```powershell
cd backend
py -3.12 -m venv .venv
.venv\Scripts\python -m pip install fastapi "sqlalchemy[asyncio]>=2" asyncpg alembic apscheduler pyproj httpx pydantic-settings geoalchemy2 uvicorn pytest pytest-asyncio ruff
.venv\Scripts\python -m alembic upgrade head
```

처음 한 번은 주유소·가격 데이터를 수집해 DB에 넣습니다(오피넷 쿼터를 씁니다).

```powershell
.venv\Scripts\python -m app.jobs.collect
```

서버를 띄웁니다. 상태는 `http://localhost:8000/healthz`, API 문서는 `http://localhost:8000/docs`에서 볼 수 있습니다.

```powershell
.venv\Scripts\python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

### 4. 앱

```powershell
cd app
Copy-Item dart_defines.example.json dart_defines.json
flutter pub get
flutter run --dart-define-from-file=dart_defines.json
```

- `dart_defines.json`에 카카오 네이티브 앱 키를 넣습니다(커밋하지 않습니다). 키가 없으면 카카오내비 연동만 동작하지 않습니다.
- 백엔드 주소 기본값은 `http://10.0.2.2:8000`(Android 에뮬레이터에서 본 PC)입니다. 실기기에서는 `--dart-define=API_BASE_URL=http://<PC IP>:8000`을 덧붙입니다.
- Windows 사용자 폴더 이름이 한글이면 `flutter test`가 셰이더 컴파일 중 죽을 수 있습니다. 환경변수 `PUB_CACHE`를 영문 경로(예: `C:/src/pub-cache`)로 지정하세요.

## 테스트

백엔드(`backend/`에서):

```powershell
.venv\Scripts\python -m pytest -q -m "not live and not integration"
```

```powershell
.venv\Scripts\python -m ruff check .
```

- `-m integration`: PostGIS DB가 필요한 통합 테스트 (`docker compose up -d db` 후)
- `-m live`: 실제 외부 API를 호출하는 테스트 (키·쿼터를 씁니다)

앱(`app/`에서):

```powershell
flutter analyze
```

```powershell
flutter test
```

## API

| 엔드포인트 | 내용 |
|---|---|
| `POST /v1/route-search` | 경로 기반 추천 |
| `GET /v1/nearby` | 주변 모드 추천 |
| `GET /v1/stations/{id}` | 주유소 상세, 전 유종 가격 |
| `GET /v1/places` | 장소 검색 (카카오 로컬 프록시) |
| `GET /v1/config` | 광고·구매 노출 플래그 |
| `POST /v1/events` | 익명 이벤트 기록 |
| `GET /healthz` | DB 연결, 마지막 수집 시각, 당일 쿼터 사용량 |

요청·응답 형식은 [docs/SPEC.md](docs/SPEC.md) 7장에 있습니다. 서버는 사용자 위치·경로·검색어를 저장하지 않습니다.

## 진행 상황과 개발 방식

- 현재 단계와 남은 일: [docs/PROGRESS.md](docs/PROGRESS.md)
- 마일스톤 M0~M6, 디자인 D1~D4 단위로 Claude Code에서 진행합니다. 순서는 [docs/WORKFLOW.md](docs/WORKFLOW.md), 디자인은 [docs/DESIGN_WORKFLOW.md](docs/DESIGN_WORKFLOW.md)를 참고하세요.
- iOS 실기기 확인(맥): [docs/IOS_SETUP.md](docs/IOS_SETUP.md)
