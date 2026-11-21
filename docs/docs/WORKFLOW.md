# 작업 안내 (사람용)

Claude Code로 이 프로젝트를 진행하는 방법. 세션을 열기 전에 이 문서의 표에서 해당 단계를 확인한다.

## 한 단계를 진행하는 순서

1. `docs/PROGRESS.md`에서 다음 단계와 준비물을 확인한다.
2. 프로젝트 폴더에서 새 세션을 연다: `claude`
3. 아래 표대로 모델과 추론 강도를 맞춘다: `/model sonnet`, `/effort medium`
4. `/milestone M1`처럼 입력한다. Claude가 계획을 보여주면 읽고 진행시킨다.
5. Claude가 완료 기준 실행 결과를 보고하면 확인한다. "사용자 확인 대기" 항목이 있으면 직접 확인하고 결과를 알려준다.
6. 커밋까지 끝나면 세션을 닫는다. 다음 단계는 새 세션에서 시작한다.

한 단계가 길어져 대화가 무거워지면 Claude에게 "PROGRESS.md 갱신해"라고 한 뒤 `/clear`하고 같은 `/milestone` 명령으로 이어간다.

## 단계별 권장 설정과 준비물

| 단계 | 모델 | 추론 강도 | 시작 전 준비 | 사람이 확인할 것 |
|---|---|---|---|---|
| M0 검증 | sonnet | medium | `.env`에 오피넷·카카오 키 | 내비 3사 경유지 실기기 테스트 |
| M1 데이터 | sonnet | medium | Docker Desktop 실행, Python 3.12 | 수집 결과의 주유소 위치가 실제와 맞는지 몇 곳 |
| M2 엔진·API | opus | high | M1 데이터 적재 완료 | 아는 경로로 검색해 결과가 상식에 맞는지 |
| M3 앱 UI | sonnet | medium | Flutter SDK, 에뮬레이터 또는 실기기 | 화면 흐름 직접 사용 |
| M4 내비 | sonnet | medium | 카카오 네이티브 앱 키, 실기기 2종 | 3사 내비 실행과 미설치 폴백 |
| M5 수익화 | sonnet | medium | AdMob 계정, 스토어 상품 등록 | 샌드박스 구매와 복원 |
| M6 출시 준비 | sonnet | medium | 약관 문안, 스토어 계정 | 실주행 10회, 스토어 제출 |

## 설정을 바꾸는 기준

- **같은 오류를 두 번 못 고치면**: `/effort high`로 올린다. 그래도 안 되면 `/model opus`.
- **단순 반복 작업**(문구 수정, 파일 이름 변경): 그대로 medium. 낮출 필요는 없다.
- **M2**는 처음부터 opus + high로 한다. 추천 순위가 이 단계의 로직에 달려 있고, 놓치기 쉬운 경우(고속도로 구간, 폴백, 쿼터)가 많다. 사용 한도가 부담되면 `/model opusplan`(계획은 opus, 구현은 sonnet)으로 대신한다.
- 모델 이름은 요금제에 따라 다를 수 있다. `/model`을 인자 없이 입력하면 선택 가능한 목록이 나온다.

## 자동으로 돌아가는 것

- **종료 검사**: Claude가 작업을 끝내려 할 때 변경된 영역의 린트와 단위 테스트가 실행된다. 실패하면 Claude가 이어서 고친다. Python이 `python` 명령으로 실행되어야 한다.
- **알림**: Claude가 입력이나 승인을 기다리면 소리가 난다.
- **권한**: 테스트, Docker, Flutter, 커밋은 묻지 않고 실행한다. `.env` 읽기는 막혀 있다. `git push`는 막지 않지만 사용자가 요청할 때만 한다.
- **검토**: 각 단계 끝에 검토 에이전트가 기획서와 대조한다.

설정 위치: `.claude/settings.json`(권한·훅), `.claude/commands/milestone.md`(진행 절차), `.claude/agents/spec-reviewer.md`(검토), `CLAUDE.md`(Claude가 매 세션 읽는 규칙).

## 처음 한 번만

1. `git init` (아직이면)
2. `.env.example`을 `.env`로 복사하고 키 입력
3. 터미널에서 `python --version`이 3.12 이상인지 확인
4. `claude` 실행 후 `/milestone M0`
