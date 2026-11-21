# iOS 실기기 확인 가이드 (맥의 AI용)

맥에서 이 저장소를 받은 사용자가 AI(Claude Code 등)에게 "docs/docs/IOS_SETUP.md대로 환경을 구성하고 iOS 실기기에서 M4를 확인하게 도와줘"라고 요청할 때 읽는 문서다. 사람이 읽어도 된다.

## 0. 먼저 읽을 것과 규칙

- 저장소 루트의 `CLAUDE.md`(프로젝트 규칙), `docs/docs/PROGRESS.md`(현재 상태, "M4 실기기 확인 절차"), `docs/docs/DECISIONS.md`의 "2026-11-20 M4 내비 연동 구현 결정"을 읽는다. 폴더 구조가 다를 수 있으니 `pubspec.yaml`이 있는 폴더를 앱 폴더(`app/`)로 본다.
- 이 작업의 목표는 **iPhone 실기기에서 3사 내비(카카오내비, TMAP, 네이버지도) 실행을 확인하는 것**이다. 기능을 새로 만들지 않는다.
- 하지 않는 것: `git push`, 네이티브 앱 키(`dart_defines.json`)의 커밋·채팅 출력, `.env` 읽기, Apple ID·비밀번호 같은 자격 증명 입력(사용자가 직접 한다), SPEC에 없는 기능 추가.
- 코드나 설정을 바꾸면 이유를 `docs/docs/DECISIONS.md`에 적고 사용자에게 알린다.
- 환경 확인 명령은 직접 실행하고 결과를 근거로 판단한다. 추측으로 버전이나 경로를 말하지 않는다.

## 1. 맥 환경 구성

각 항목을 명령으로 확인하고, 없을 때만 설치한다. 설치는 Homebrew와 공식 방법을 쓴다.

1. Xcode: `xcodebuild -version`. 없으면 사용자가 App Store에서 설치하도록 안내한다(수 GB, 사용자가 해야 함). 설치 후 `sudo xcode-select --switch /Applications/Xcode.app` 와 `sudo xcodebuild -runFirstLaunch`, 라이선스 동의(`sudo xcodebuild -license accept`)는 사용자 승인을 받고 실행한다.
2. Flutter: `flutter --version`. 이 프로젝트는 Dart `^3.14.0`이 필요하다(`pubspec.yaml`의 `environment.sdk`). 기존 개발 PC는 Flutter 3.50.0(DECISIONS 기록)을 썼다. 버전이 모자라면 공식 안내(docs.flutter.dev)대로 설치하거나 `flutter upgrade`를 한다.
3. CocoaPods: `pod --version`. 없으면 `brew install cocoapods`.
4. `flutter doctor -v`를 실행해 Xcode, CocoaPods, 연결된 iOS 기기 항목이 문제없는지 본다. 문제가 있으면 안내대로 고친다.
5. 한글 사용자명 경로 문제(Windows에서 `PUB_CACHE`가 필요했던 것)는 맥에서는 보통 해당 없다. 사용자 폴더에 비 ASCII 문자가 있어 같은 증상(셰이더 컴파일 중 crash)이 나오면 `PUB_CACHE`를 ASCII 경로로 지정한다.

## 2. 프로젝트 준비

1. 앱 폴더에서 `flutter pub get`.
2. 현재 `ios/Podfile`이 저장소에 없다(윈도우에서 만든 프로젝트라 생성되지 않았고, Flutter 3.50은 플러그인을 Swift Package Manager 또는 CocoaPods로 연결한다). 먼저 `flutter build ios --no-codesign --dart-define-from-file=dart_defines.json`처럼 한 번 빌드해 어떤 방식으로 연결되는지 본다. 카카오 SDK 등 플러그인이 CocoaPods를 요구하면 `ios/`에서 `pod install`(실패하면 `pod repo update` 후 재시도)을 하고, 생성된 `Podfile`·`Podfile.lock`은 변경 사항으로 사용자에게 알린다. iOS 최소 버전은 프로젝트에 15.0으로 설정돼 있고 카카오내비 SDK 요구(13.0 이상)보다 높아 문제없다.
3. 네이티브 앱 키 파일: `dart_defines.json`은 git에 없다. 앱 폴더의 `dart_defines.example.json`을 복사해 `dart_defines.json`을 만들고, **사용자에게 카카오 네이티브 앱 키를 요청해 값만 채운다**(카카오 디벨로퍼스 → oil-pick 앱 → 플랫폼 키 → 네이티브 앱 키). 이 파일은 `.gitignore`에 들어 있다. `git status`에 나타나면 멈추고 사용자에게 알린다.
4. 카카오 쪽 iOS 번들 ID 등록은 이미 끝났다(`com.oilpick.oilpick`). 번들 ID를 바꾸면 카카오 앱 설정도 같이 바꿔야 하므로 바꾸지 않는다.

## 3. Xcode 서명 설정 (사용자가 직접 해야 하는 부분)

Apple 계정 로그인과 서명은 사용자가 Xcode에서 한다. AI는 단계를 안내하고 결과를 확인한다.

1. `open ios/Runner.xcworkspace`(`.xcodeproj`가 아니라 `.xcworkspace`).
2. Runner 타깃 → Signing & Capabilities → Team을 사용자의 Apple ID(무료 계정도 기기 테스트 가능)로 선택, "Automatically manage signing" 켬.
3. Bundle Identifier는 `com.oilpick.oilpick`. 이미 다른 개발자가 쓰는 ID라는 오류가 나면 사용자에게 알리고 선택지를 준다. 접미사를 붙이면(예: `com.oilpick.oilpick.test`) 카카오 iOS 번들 ID 등록도 같은 값으로 추가해야 하고, 네이버지도 `appname`(`lib/navi/navi_launcher.dart`의 `appIdentifier`)도 맞춰야 한다. 되돌리기 어려운 변경이니 사용자가 정하게 한다.
4. iPhone: 케이블 연결, "이 컴퓨터를 신뢰", 설정 → 개인정보 보호 및 보안 → 개발자 모드 켜고 재시작.

## 4. 백엔드 주소와 iOS의 http 허용

- 앱은 `--dart-define=API_BASE_URL`로 백엔드 주소를 받는다(기본값은 Android 에뮬레이터용 `http://10.0.2.2:8000`이라 iPhone에서는 반드시 바꿔야 한다). 백엔드는 윈도우 PC에서 `0.0.0.0:8000`으로 떠 있어야 하고, iPhone과 같은 네트워크의 PC IP를 쓴다(윈도우 방화벽이 8000 포트를 막지 않는지도 사용자에게 확인).
- iOS는 기본적으로 http 통신(App Transport Security)을 막는다. 처음 실행해 "서버에 연결할 수 없어요"가 나오면 원인 후보는 두 가지다. (a) 주소·방화벽 문제, (b) ATS 차단. `Info.plist`에 `NSAppTransportSecurity` 설정이 없다(현재 상태). 사설 IP의 http는 `NSAllowsLocalNetworking`으로 허용되는지 Apple 문서로 확인하고, 필요하면 최소 범위만 추가한다(`NSAllowsArbitraryLoads`는 쓰지 않는다). iOS 14 이상에서는 로컬 네트워크 접근 권한 안내문(`NSLocalNetworkUsageDescription`)이 필요할 수 있다. 이 변경은 개발 확인용이며 출시(M6) 전에 https 배포 주소로 바꾸면서 다시 정리한다는 점을 DECISIONS에 적는다.

## 5. 실행

앱 폴더에서(기기 ID는 `flutter devices`로 확인):

```
flutter run -d <기기 ID> --dart-define-from-file=dart_defines.json --dart-define=API_BASE_URL=http://<PC IP>:8000
```

처음 설치하면 iPhone에서 설정 → 일반 → VPN 및 기기 관리에서 개발자 앱 신뢰가 필요하다. 위치 권한 요청은 "앱 사용 중 허용"을 고른다.

## 6. 확인 항목 (사용자가 폰을 조작하고 AI는 기록한다)

앱 설정 화면에서 주력 내비를 바꿔 가며 확인한다. 결과 화면은 홈의 최근 목적지 칩이나 검색으로 연다.

| # | 확인 | 기대 결과 |
|---|---|---|
| 1 | 카카오내비 설치됨: 결과 카드 `카카오내비로 경유지 안내` | 카카오내비가 열리고 [현위치 → 주유소 → 목적지] 경로 |
| 2 | 카카오내비: 상세 시트 `주유소만 안내` | 주유소가 목적지 |
| 3 | 네이버지도 설치됨: `네이버지도로 경유지 안내` | 앱이 열리고 경유지가 표시됨 |
| 4 | 네이버지도: `주유소만 안내` | 주유소가 목적지 |
| 5 | **TMAP 설치됨, 두 가지를 따로 확인** | (a) 기본 실행(스위치 꺼짐): `TMAP으로 주유소만 안내`를 누르면 앱이 열리고 주유소가 목적지(`goalx/goaly`). (b) 경유 실험: `flutter run`에 `--dart-define=TMAP_VIA=true`를 더하면 버튼이 `TMAP으로 경유지 안내`로 바뀐다. 눌러서 [현위치 → 주유소 → 목적지]로 열리는지, 목적지만 열리는지, 안 열리는지를 사용자에게 알린다(앱 화면과 `flutter run` 로그 포함). 공식 SDK 키(`rGoName/rGoX/rGoY`, `rV1Name/rV1X/rV1Y`)를 URL에 넣은 비공식 방식이라 안 열릴 수 있다. 결과가 좋아도 기본값(스위치)은 사용자가 정하기 전에 바꾸지 않는다 |
| 6 | `다른 내비` 시트에서 나머지 두 내비 실행 | 각각 위 결과와 같음 |
| 7 | 내비 앱 삭제 후 같은 버튼 | App Store로 이동(카카오내비는 설치 안내 웹페이지) |

각 항목의 결과를 표로 모아 `docs/docs/PROGRESS.md`의 M4 항목에 적는다. 기기 모델, iOS 버전, 세 내비 앱의 버전을 반드시 함께 적는다(M0에서 빠졌던 정보다). 실패한 항목은 로그(`flutter run` 출력)와 함께 사용자에게 보고한다.

## 7. 끝내기

- 확인 결과와 변경한 파일을 정리해 보고한다. 변경이 있으면 `M4: …` 형식으로 커밋하되 `dart_defines.json`이 포함되지 않았는지 `git show --stat`로 확인한다. push는 하지 않고 사용자가 한다.
- 모든 항목이 통과하면 PROGRESS의 M4 상태를 "완료"로 바꿀 수 있도록 사용자에게 알린다(Android 실기기 결과가 아직이면 그 사실을 적는다).
