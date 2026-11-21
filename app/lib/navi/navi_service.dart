import '../core/models.dart';
import 'kakao_navi.dart';
import 'naver_navi.dart';
import 'navi_launcher.dart';
import 'tmap_navi.dart';

enum NaviOutcome { launched, notInstalled, storeOpened, failed }

/// 내비 실행 + 미설치 안내·스토어 이동(SPEC 8.2, DESIGN 7.7).
class NaviService {
  NaviService({
    NaviLauncher Function(Navi)? launcherFor,
    this.opener = const UrlLauncherOpener(),
    bool kakaoReady = false,
  }) : _launcherFor = launcherFor ?? _defaultLauncher(kakaoReady, opener);

  final NaviLauncher Function(Navi) _launcherFor;
  final UrlOpener opener;

  static NaviLauncher Function(Navi) _defaultLauncher(bool kakaoReady, UrlOpener opener) {
    final kakao = KakaoNaviLauncher(sdkReady: kakaoReady);
    final tmap = TmapNaviLauncher(opener: opener);
    final naver = NaverNaviLauncher(opener: opener);
    return (n) => switch (n) {
          Navi.kakao => kakao,
          Navi.tmap => tmap,
          Navi.naver => naver,
        };
  }

  /// 사용자가 고른 뒤에 [navi]의 스토어(또는 설치 안내 페이지)를 연다.
  Future<NaviOutcome> openStore(Navi navi) async {
    try {
      return await opener.open(_launcherFor(navi).storeUrl) ? NaviOutcome.storeOpened : NaviOutcome.failed;
    } catch (_) {
      return NaviOutcome.failed;
    }
  }

  /// 경유지 지원 내비는 [destination] 경유로, 미지원(TMAP)은 [station]만 목적지로 연다.
  /// [destination]이 null이면(주변 모드) 항상 주유소만 안내한다.
  Future<NaviOutcome> launch(
    Navi navi, {
    required Candidate station,
    Place? destination,
    required bool viaStation,
  }) async {
    final useVia = viaStation && destination != null && navi.supportsVia;
    final goal = useVia ? destination : station.asPlace;
    final via = useVia ? station.asPlace : null;
    final launcher = _launcherFor(navi);
    try {
      // 미설치면 묻지 않고 스토어로 보내지 않는다. 호출한 쪽이 먼저 사용자에게 묻는다(7.7).
      if (!await launcher.isInstalled()) return NaviOutcome.notInstalled;
      await launcher.launch(destination: goal, via: via);
      return NaviOutcome.launched;
    } catch (_) {
      return NaviOutcome.failed;
    }
  }
}

String naviOutcomeMessage(Navi navi, NaviOutcome o) => switch (o) {
      NaviOutcome.launched || NaviOutcome.notInstalled => '',
      NaviOutcome.storeOpened => '${navi.label} 앱이 설치되어 있지 않아 스토어를 열었어요',
      NaviOutcome.failed => '${navi.label} 앱을 열지 못했어요',
    };
