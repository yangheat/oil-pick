# 주유픽(OilPick)

경로 기반 순이득 최대 주유소 추천 앱. Flutter 앱(`/app`) + FastAPI 백엔드(`/backend`) + PostGIS.

## 기준 문서

- `docs/SPEC.md`: 기획서. 무엇을 만들지의 유일한 기준이다.
- `docs/PROGRESS.md`: 현재 단계와 다음 할 일. 세션을 시작하면 먼저 읽고, 끝내기 전에 갱신한다.
- `docs/DECISIONS.md`: SPEC과 다르게 정한 것, `[확인 필요]` 항목의 검증 결과.
- `docs/DESIGN.md`: 디자인 기획서. 앱 화면의 색·글꼴·배치·모션을 고칠 때의 기준이다. 마일스톤과 따로 `/design D1`처럼 진행한다(사람용 순서는 `docs/DESIGN_WORKFLOW.md`, 시안은 `docs/design-refs/mockup.html`).
- `docs/WORKFLOW.md`: 사람이 읽는 작업 순서와 단계별 권장 모델.

## 작업 방식

- 마일스톤 하나를 세션 하나에서 진행한다. `/milestone M1`처럼 시작한다.
- 대화 내용에 의존하지 않는다. 다음 세션이 알아야 할 것은 PROGRESS.md나 DECISIONS.md에 적는다.
- SPEC에 없는 기능은 만들지 않는다. SPEC이 틀렸거나 모호하면 추측하지 말고 DECISIONS.md에 적은 뒤 사용자에게 묻는다.
- 외부 API의 필드명·파라미터는 공식 문서나 `backend/tests/fixtures/`의 실응답으로 확인한 것만 쓴다.
- 마일스톤이 끝나면 커밋한다. `git push`는 사용자가 요청할 때만 한다(저장소: github.com/yangheat/oil-pick, 브랜치 `main`).
- `.env`는 읽지 않는다. 필요한 변수 이름은 `.env.example`에서 확인한다.

## 명령

백엔드(`backend/`에서 실행, 의존성은 `backend/.venv`에 설치한다. 종료 검사도 이 가상환경을 쓴다):

- 테스트: `python -m pytest -q -m "not live and not integration"`
- 통합 테스트(DB 필요): `docker compose up -d db` 후 `python -m pytest -q -m integration`
- 실호출 테스트(키·쿼터 사용, 사용자가 요청할 때만): `python -m pytest -q -m live`
- 린트: `python -m ruff check .`
- 마이그레이션: `python -m alembic upgrade head`

앱(`app/`에서 실행):

- 분석: `flutter analyze`
- 테스트: `flutter test`

pytest 마커 `live`, `integration`은 `backend/pyproject.toml`에 등록해 둔다.

## 자동 검사

작업을 끝내려 하면 `.claude/hooks/stop_check.py`가 변경된 영역의 린트와 단위 테스트를 실행한다. 실패하면 그 출력이 돌아오니 고친 뒤 끝낸다. 검사를 우회하도록 훅이나 테스트를 수정하지 않는다.

## 환경

- Windows. 경로 구분과 셸 차이에 주의한다. 스크립트는 셸 대신 Python으로 쓴다.
- 실기기 확인, 스토어·AdMob 콘솔 작업은 사용자가 한다. 필요한 시점에 무엇을 확인해야 하는지 구체적으로 요청한다.
