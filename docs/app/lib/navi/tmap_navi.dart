import '../core/models.dart';
import 'navi_launcher.dart';

/// TMAP `tmap://route?goalx&goaly&goalname`(M0 실기기에서 목적지 설정 확인, DECISIONS 2026-11-19).
/// 경유지 방법이 없어 항상 목적지만 안내한다. 호출하는 쪽이 목적지에 주유소를 넣는다.
Uri tmapGoalUri(Place goal) => Uri.parse(
      'tmap://route?goalx=${goal.lng}&goaly=${goal.lat}&goalname=${Uri.encodeComponent(goal.name)}',
    );

class TmapNaviLauncher implements NaviLauncher {
  TmapNaviLauncher({this.opener = const UrlLauncherOpener(), bool? ios}) : _ios = ios ?? isIosPlatform;
  final UrlOpener opener;
  final bool _ios;

  @override
  Future<bool> isInstalled() => opener.canOpen(Uri.parse('tmap://'));

  @override
  Future<void> launch({required Place destination, Place? via}) async {
    // 경유지를 조용히 무시하면 엉뚱한 경로가 되므로 호출 규칙 위반으로 막는다.
    if (via != null) throw ArgumentError('TMAP은 경유지를 지원하지 않아요');
    final ok = await opener.open(tmapGoalUri(destination));
    if (!ok) throw StateError('TMAP을 열지 못했어요');
  }

  @override
  Uri get storeUrl => _ios
      ? Uri.parse('https://apps.apple.com/kr/app/id431589174')
      : Uri.parse('market://details?id=com.skt.tmap.ku');
}
