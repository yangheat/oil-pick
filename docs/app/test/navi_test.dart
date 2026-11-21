import 'package:flutter_test/flutter_test.dart';
import 'package:kakao_flutter_sdk_navi/kakao_flutter_sdk_navi.dart' as kakao;
import 'package:oilpick/core/models.dart';
import 'package:oilpick/navi/kakao_navi.dart';
import 'package:oilpick/navi/naver_navi.dart';
import 'package:oilpick/navi/navi_launcher.dart';
import 'package:oilpick/navi/navi_service.dart';
import 'package:oilpick/navi/tmap_navi.dart';

import 'helpers.dart';

const dest = Place(name: '수원시청', address: '', lat: 37.2636, lng: 127.0286);
const station = Place(name: 'A 주유소', address: '', lat: 37.41, lng: 127.03);

class FakeOpener implements UrlOpener {
  FakeOpener({this.installedSchemes = const {}, this.openResult = true});
  final Set<String> installedSchemes;
  bool openResult;
  final opened = <Uri>[];

  @override
  Future<bool> canOpen(Uri uri) async => installedSchemes.contains(uri.scheme);

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return openResult;
  }
}

class FakeKakao implements KakaoNaviGateway {
  FakeKakao({this.installed = true});
  bool installed;
  final calls = <KakaoNaviArgs>[];

  @override
  Future<bool> isInstalled() async => installed;

  @override
  Future<void> navigate(KakaoNaviArgs args) async => calls.add(args);
}

class FakeLauncher implements NaviLauncher {
  FakeLauncher({this.installed = true, Uri? store, this.error}) : storeUrl = store ?? Uri.parse('market://details?id=x');
  bool installed;
  Object? error;
  final launches = <(Place, Place?)>[];

  @override
  final Uri storeUrl;

  @override
  Future<bool> isInstalled() async => installed;

  @override
  Future<void> launch({required Place destination, Place? via}) async {
    if (error != null) throw error!;
    launches.add((destination, via));
  }
}

void main() {
  group('실행 인자', () {
    test('네이버: 경유지는 v1lat/v1lng/v1name, 출발지 생략, appname', () {
      final u = naverRouteUri(destination: dest, via: station);
      expect(u.scheme, 'nmap');
      expect(u.host, 'route');
      expect(u.path, '/car');
      expect(u.queryParameters, {
        'dlat': '37.2636',
        'dlng': '127.0286',
        'dname': '수원시청',
        'v1lat': '37.41',
        'v1lng': '127.03',
        'v1name': 'A 주유소',
        'appname': 'com.oilpick.oilpick',
      });
      expect(u.queryParameters.containsKey('slat'), isFalse);
      // 이름은 퍼센트 인코딩된다(공백은 %20).
      expect(u.toString(), contains('v1name=A%20%EC%A3%BC%EC%9C%A0%EC%86%8C'));
    });

    test('네이버: 경유지 없으면 v1 파라미터 없음', () {
      final u = naverRouteUri(destination: station);
      expect(u.queryParameters.keys, containsAll(['dlat', 'dlng', 'dname', 'appname']));
      expect(u.queryParameters.keys.any((k) => k.startsWith('v1')), isFalse);
    });

    test('TMAP 경유: 공식 SDK 키 rGo*/rV1*, 출발지 생략', () {
      final u = tmapRouteUri(destination: dest, via: station);
      expect(u.scheme, 'tmap');
      expect(u.host, 'route');
      expect(u.queryParameters, {
        'rGoName': '수원시청',
        'rGoX': '127.0286',
        'rGoY': '37.2636',
        'rV1Name': 'A 주유소',
        'rV1X': '127.03',
        'rV1Y': '37.41',
      });
      expect(u.queryParameters.keys.any((k) => k.startsWith('rSt')), isFalse);
    });

    test('TMAP: goalx=경도, goaly=위도, goalname', () {
      final u = tmapGoalUri(station);
      expect(u.scheme, 'tmap');
      expect(u.host, 'route');
      expect(u.queryParameters, {'goalx': '127.03', 'goaly': '37.41', 'goalname': 'A 주유소'});
    });

    test('카카오: x=경도 y=위도, 경유지 1개, WGS84 명시', () {
      final a = kakaoNaviArgs(destination: dest, via: station);
      expect(a.destination.name, '수원시청');
      expect(a.destination.x, '127.0286');
      expect(a.destination.y, '37.2636');
      expect(a.viaList, hasLength(1));
      expect(a.viaList!.single.x, '127.03');
      expect(a.viaList!.single.y, '37.41');
      expect(a.option.coordType, kakao.CoordType.wgs84);
    });

    test('카카오: 경유지 없으면 viaList null', () {
      expect(kakaoNaviArgs(destination: station).viaList, isNull);
    });
  });

  group('런처', () {
    test('설치 여부는 스킴으로 판단한다', () async {
      final o = FakeOpener(installedSchemes: {'nmap'});
      expect(await NaverNaviLauncher(opener: o).isInstalled(), isTrue);
      expect(await TmapNaviLauncher(opener: o).isInstalled(), isFalse);
    });

    test('TMAP: 경유지가 있으면 경유 URL, 없으면 목적지 URL로 연다', () async {
      final o = FakeOpener(installedSchemes: {'tmap'});
      final l = TmapNaviLauncher(opener: o);
      await l.launch(destination: dest, via: station);
      await l.launch(destination: station);
      expect(o.opened[0].queryParameters.containsKey('rV1X'), isTrue);
      expect(o.opened[1].queryParameters.keys, containsAll(['goalx', 'goaly', 'goalname']));
    });

    test('스토어 주소는 플랫폼별', () {
      expect(NaverNaviLauncher(ios: false).storeUrl.toString(), 'market://details?id=com.nhn.android.nmap');
      expect(NaverNaviLauncher(ios: true).storeUrl.toString(), 'https://apps.apple.com/kr/app/id311867728');
      expect(TmapNaviLauncher(ios: false).storeUrl.toString(), 'market://details?id=com.skt.tmap.ku');
      expect(TmapNaviLauncher(ios: true).storeUrl.toString(), 'https://apps.apple.com/kr/app/id431589174');
    });

    test('카카오: 키가 없으면 SDK를 부르지 않고 실패시킨다', () async {
      final g = FakeKakao();
      final l = KakaoNaviLauncher(gateway: g, sdkReady: false);
      expect(await l.isInstalled(), isTrue);
      expect(() => l.launch(destination: dest), throwsStateError);
      expect(g.calls, isEmpty);
    });

    test('카카오: 설치 여부와 실행은 SDK 경계로 위임한다', () async {
      final g = FakeKakao(installed: false);
      final l = KakaoNaviLauncher(gateway: g);
      expect(await l.isInstalled(), isFalse);
      await l.launch(destination: dest, via: station);
      expect(g.calls.single.viaList, hasLength(1));
    });
  });

  group('NaviService', () {
    final c = cand('A', name: 'A 주유소');

    NaviService service(Map<Navi, FakeLauncher> m, FakeOpener o) =>
        NaviService(launcherFor: (n) => m[n]!, opener: o);

    test('경유지 지원 내비: 목적지 경유로 연다', () async {
      final l = FakeLauncher();
      final s = service({Navi.kakao: l}, FakeOpener());
      final r = await s.launch(Navi.kakao, station: c, destination: dest, viaStation: true);
      expect(r, NaviOutcome.launched);
      expect(l.launches.single.$1.name, '수원시청');
      expect(l.launches.single.$2!.name, 'A 주유소');
    });

    test('주유소만 안내: 주유소가 목적지, 경유지 없음', () async {
      final l = FakeLauncher();
      final s = service({Navi.naver: l}, FakeOpener());
      await s.launch(Navi.naver, station: c, destination: dest, viaStation: false);
      expect(l.launches.single.$1.name, 'A 주유소');
      expect(l.launches.single.$2, isNull);
    });

    test('TMAP은 경유지 안내를 요청해도 주유소만 안내한다(실험 스위치 꺼짐)', () async {
      final l = FakeLauncher();
      final s = service({Navi.tmap: l}, FakeOpener());
      await s.launch(Navi.tmap, station: c, destination: dest, viaStation: true);
      expect(l.launches.single.$1.name, 'A 주유소');
      expect(l.launches.single.$2, isNull);
    });

    test('목적지가 없으면(주변 모드) 경유지 안내를 요청해도 주유소만 안내한다', () async {
      final l = FakeLauncher();
      final s = service({Navi.kakao: l}, FakeOpener());
      await s.launch(Navi.kakao, station: c, viaStation: true);
      expect(l.launches.single.$2, isNull);
    });

    test('미설치면 스토어를 열지 않고 notInstalled를 돌려준다(먼저 묻는다, DESIGN 7.7)', () async {
      final l = FakeLauncher(installed: false, store: Uri.parse('market://details?id=abc'));
      final o = FakeOpener();
      final r = await service({Navi.naver: l}, o).launch(Navi.naver, station: c, destination: dest, viaStation: true);
      expect(r, NaviOutcome.notInstalled);
      expect(o.opened, isEmpty);
      expect(l.launches, isEmpty);
    });

    test('사용자가 고른 뒤 openStore가 스토어를 연다', () async {
      final l = FakeLauncher(installed: false, store: Uri.parse('market://details?id=abc'));
      final o = FakeOpener();
      final r = await service({Navi.naver: l}, o).openStore(Navi.naver);
      expect(r, NaviOutcome.storeOpened);
      expect(o.opened.single.toString(), 'market://details?id=abc');
    });

    test('스토어를 못 열면 실패', () async {
      final l = FakeLauncher(installed: false);
      final r = await service({Navi.naver: l}, FakeOpener(openResult: false)).openStore(Navi.naver);
      expect(r, NaviOutcome.failed);
    });

    test('실행 중 예외는 실패로 돌려준다', () async {
      final l = FakeLauncher(error: StateError('x'));
      final r = await service({Navi.kakao: l}, FakeOpener()).launch(Navi.kakao, station: c, destination: dest, viaStation: true);
      expect(r, NaviOutcome.failed);
    });

    test('결과 문구', () {
      expect(naviOutcomeMessage(Navi.tmap, NaviOutcome.launched), '');
      expect(naviOutcomeMessage(Navi.tmap, NaviOutcome.notInstalled), '');
      expect(naviOutcomeMessage(Navi.tmap, NaviOutcome.storeOpened), 'TMAP 앱이 설치되어 있지 않아 스토어를 열었어요');
      expect(naviOutcomeMessage(Navi.naver, NaviOutcome.failed), '네이버지도 앱을 열지 못했어요');
    });
  });
}
