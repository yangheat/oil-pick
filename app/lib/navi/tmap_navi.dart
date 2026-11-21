import '../core/models.dart';
import 'navi_launcher.dart';

/// 목적지만 안내: `tmap://route?goalx&goaly&goalname`(M0 실기기에서 목적지 설정 확인, DECISIONS 2026-11-19).
Uri tmapGoalUri(Place goal) => Uri.parse(
      'tmap://route?goalx=${goal.lng}&goaly=${goal.lat}&goalname=${Uri.encodeComponent(goal.name)}',
    );

/// 경유지 안내: TMAP 공식 앱 연동 SDK(TMapTapi `invokeRoute`)의 routeInfo 키 `rGoName/rGoX/rGoY`(목적지),
/// `rV1Name/rV1X/rV1Y`(경유지1)를 같은 이름의 URL 파라미터로 넘긴다. 출발지(`rSt*`)는 생략 = 현위치.
/// 공식 문서(tmapapi.tmapmobility.com)에는 SDK 메서드만 있고 URL 형태는 없다. 키 이름은 공식이지만
/// URL로 전달되는 것은 실기기 확인 전이다(DECISIONS 2026-11-21).
Uri tmapRouteUri({required Place destination, required Place via}) => Uri.parse(
      'tmap://route?rGoName=${Uri.encodeComponent(destination.name)}&rGoX=${destination.lng}&rGoY=${destination.lat}'
      '&rV1Name=${Uri.encodeComponent(via.name)}&rV1X=${via.lng}&rV1Y=${via.lat}',
    );

class TmapNaviLauncher implements NaviLauncher {
  TmapNaviLauncher({this.opener = const UrlLauncherOpener(), bool? ios}) : _ios = ios ?? isIosPlatform;
  final UrlOpener opener;
  final bool _ios;

  @override
  Future<bool> isInstalled() => opener.canOpen(Uri.parse('tmap://'));

  @override
  Future<void> launch({required Place destination, Place? via}) async {
    final uri = via == null ? tmapGoalUri(destination) : tmapRouteUri(destination: destination, via: via);
    final ok = await opener.open(uri);
    if (!ok) throw StateError('TMAP을 열지 못했어요');
  }

  @override
  Uri get storeUrl => _ios
      ? Uri.parse('https://apps.apple.com/kr/app/id431589174')
      : Uri.parse('market://details?id=com.skt.tmap.ku');
}
