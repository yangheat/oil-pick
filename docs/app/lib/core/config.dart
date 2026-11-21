/// 백엔드 주소. 에뮬레이터는 호스트 PC를 10.0.2.2로 본다.
/// 실기기는 `--dart-define=API_BASE_URL=http://<PC IP>:8000`으로 바꾼다.
const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000');

/// 카카오 네이티브 앱 키(카카오내비 SDK). `--dart-define-from-file=dart_defines.json`으로 넣는다.
/// 비어 있으면 카카오내비는 실행하지 않고 안내만 한다.
const kakaoNativeAppKey = String.fromEnvironment('KAKAO_NATIVE_APP_KEY');

/// TMAP 경유지 안내 실험 스위치. `--dart-define=TMAP_VIA=true`로 켠다.
/// TMAP 공식 앱 연동은 SDK + 앱 키 인증이 필요하고, URL만으로 경유지가 열리는지는 확인되지 않았다.
/// 실기기에서 확인하기 전에는 꺼 두고 "주유소만 안내"로 동작시킨다(DECISIONS 2026-11-21).
const tmapViaExperiment = bool.fromEnvironment('TMAP_VIA');

/// 서버 응답에 source_notice가 없을 때 쓰는 출처 문구(SPEC 8.1 공통).
const defaultSourceNotice = '유가정보 출처: 한국석유공사 오피넷';
