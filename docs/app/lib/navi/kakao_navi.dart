import 'package:kakao_flutter_sdk_navi/kakao_flutter_sdk_navi.dart' as kakao;

import '../core/models.dart';
import 'navi_launcher.dart';

/// 카카오내비 SDK 인자. SDK 기본 좌표계가 KATEC이라 WGS84를 명시한다. x=경도, y=위도(문자열).
typedef KakaoNaviArgs = ({kakao.Location destination, List<kakao.Location>? viaList, kakao.NaviOption option});

KakaoNaviArgs kakaoNaviArgs({required Place destination, Place? via}) {
  kakao.Location loc(Place p) => kakao.Location(name: p.name, x: '${p.lng}', y: '${p.lat}');
  return (
    destination: loc(destination),
    viaList: via == null ? null : [loc(via)],
    option: kakao.NaviOption(coordType: kakao.CoordType.wgs84),
  );
}

/// SDK 호출 경계. 테스트에서 가짜로 바꾼다.
abstract class KakaoNaviGateway {
  Future<bool> isInstalled();
  Future<void> navigate(KakaoNaviArgs args);
}

class KakaoSdkGateway implements KakaoNaviGateway {
  const KakaoSdkGateway();

  @override
  Future<bool> isInstalled() => kakao.NaviApi.instance.isKakaoNaviInstalled();

  @override
  Future<void> navigate(KakaoNaviArgs a) =>
      kakao.NaviApi.instance.navigate(destination: a.destination, viaList: a.viaList, option: a.option);
}

class KakaoNaviLauncher implements NaviLauncher {
  KakaoNaviLauncher({this.gateway = const KakaoSdkGateway(), this.sdkReady = true});
  final KakaoNaviGateway gateway;

  /// 네이티브 앱 키로 SDK를 초기화했는지. 아니면 SDK를 부르지 않는다.
  final bool sdkReady;

  @override
  Future<bool> isInstalled() async {
    // 키가 없을 때 스토어로 보내지 않고 launch에서 이유를 알리도록 설치된 것으로 답한다.
    if (!sdkReady) return true;
    return gateway.isInstalled();
  }

  @override
  Future<void> launch({required Place destination, Place? via}) async {
    if (!sdkReady) throw StateError('카카오 네이티브 앱 키가 설정되지 않았어요');
    await gateway.navigate(kakaoNaviArgs(destination: destination, via: via));
  }

  /// SDK가 제공하는 설치 안내 페이지(Android·iOS 공통, 스토어로 이어진다).
  @override
  Uri get storeUrl => Uri.parse(kakao.NaviApi.webNaviInstall);
}
