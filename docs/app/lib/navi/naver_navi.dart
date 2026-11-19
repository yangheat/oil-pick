import '../core/models.dart';
import 'navi_launcher.dart';

/// 네이버지도 `nmap://route/car`(공식 문서: guide.ncloud-docs.com application-maps-url-scheme).
/// 출발지를 생략하면 현위치가 출발지다. 경유지는 v1lat/v1lng/v1name, `appname` 필수.
Uri naverRouteUri({required Place destination, Place? via}) {
  final q = <String, String>{
    'dlat': '${destination.lat}',
    'dlng': '${destination.lng}',
    'dname': destination.name,
    if (via != null) ...{
      'v1lat': '${via.lat}',
      'v1lng': '${via.lng}',
      'v1name': via.name,
    },
    'appname': appIdentifier,
  };
  // 이름의 공백은 문서 예시대로 %20이어야 한다(Uri.queryParameters는 +로 인코딩해 iOS에서 공백으로 풀리지 않을 수 있다).
  final query = q.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
  return Uri.parse('nmap://route/car?$query');
}

class NaverNaviLauncher implements NaviLauncher {
  NaverNaviLauncher({this.opener = const UrlLauncherOpener(), bool? ios}) : _ios = ios ?? isIosPlatform;
  final UrlOpener opener;
  final bool _ios;

  @override
  Future<bool> isInstalled() => opener.canOpen(Uri.parse('nmap://'));

  @override
  Future<void> launch({required Place destination, Place? via}) async {
    final ok = await opener.open(naverRouteUri(destination: destination, via: via));
    if (!ok) throw StateError('네이버지도를 열지 못했어요');
  }

  @override
  Uri get storeUrl => _ios
      ? Uri.parse('https://apps.apple.com/kr/app/id311867728')
      : Uri.parse('market://details?id=com.nhn.android.nmap');
}
