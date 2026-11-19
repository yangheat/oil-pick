import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/app.dart';
import 'package:oilpick/core/api.dart';
import 'package:oilpick/core/location.dart';
import 'package:oilpick/core/models.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/core/storage.dart';
import 'package:oilpick/navi/navi_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  required FakeApi api,
  FakeLocation? location,
  Map<String, Object> prefsValues = const {},
  NaviService? navi,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiProvider.overrideWithValue(api),
      locationServiceProvider.overrideWithValue(location ?? FakeLocation()),
      if (navi != null) naviServiceProvider.overrideWithValue(navi),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OilPickApp()));
  await tester.pumpAndSettle();
  return container;
}

/// 실행 요청만 기록하는 가짜 내비 서비스.
class RecordingNavi extends NaviService {
  RecordingNavi([this.outcome = NaviOutcome.launched]);
  NaviOutcome outcome;
  final calls = <({Navi navi, String station, String? destination, bool via})>[];

  @override
  Future<NaviOutcome> launch(Navi navi, {required Candidate station, Place? destination, required bool viaStation}) async {
    calls.add((navi: navi, station: station.name, destination: destination?.name, via: viaStation));
    return outcome;
  }
}

void main() {
  const onboarded = <String, Object>{'onboarding_done': true};

  testWidgets('온보딩 → 홈 → 검색 → 결과 → 상세 → 설정 흐름, 정렬·필터는 재호출 없음', (tester) async {
    final api = FakeApi();
    final loc = FakeLocation();
    final c = await pumpApp(tester, api: api, location: loc);

    // 온보딩 1/4: 내비 선택
    expect(find.text('주로 쓰는 내비를 골라 주세요'), findsOneWidget);
    await tester.tap(find.text('네이버지도'));
    await tester.pump();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    // 2/4: 유종
    expect(find.text('어떤 기름을 넣나요?'), findsOneWidget);
    await tester.tap(find.text('경유'));
    await tester.pump();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    // 3/4: 주유량·연비
    expect(find.text('주유량과 연비를 알려 주세요'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.enterText(find.byType(TextField).last, '10');
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    // 4/4: 위치 권한
    expect(find.text('위치 권한이 필요해요'), findsOneWidget);
    await tester.tap(find.text('위치 권한 허용'));
    await tester.pumpAndSettle();
    expect(loc.requests, 1);

    final s = c.read(settingsProvider);
    expect(s.onboardingDone, isTrue);
    expect(s.navi.id, 'naver');
    expect(s.fuel.api, 'diesel');
    expect(s.liters, 30);
    expect(s.kmpl, 10);

    // 홈: 주변 TOP 5
    expect(find.text('주변 3km 순이득 TOP 5'), findsOneWidget);
    expect(api.nearbyCalls, 1);
    expect(find.text('A주유소'), findsOneWidget);
    expect(find.text('최적 가성비'), findsOneWidget);

    // 검색 → 결과
    await tester.tap(find.text('어디로 가세요?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '강남');
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.placeCalls, 0, reason: '디바운스 300ms 전에는 호출하지 않는다');
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(api.placeCalls, 1);
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();

    expect(api.routeCalls, 1);
    expect(find.text('현위치'), findsOneWidget);
    expect(find.text('경로상 중간값 대비 약 2,506원 절약'), findsOneWidget);
    expect(find.text('원래 경로 대비 +700m · 약 1분'), findsOneWidget);
    expect(find.text('네이버지도로 경유지 안내'), findsWidgets);

    // 정렬: 최저가순 → B가 맨 위. 서버 재호출 없음
    await tester.tap(find.text('최저가순'));
    await tester.pumpAndSettle();
    final yB = tester.getTopLeft(find.text('B주유소')).dy;
    final yA = tester.getTopLeft(find.text('A주유소')).dy;
    expect(yB, lessThan(yA));
    // 필터: 세차 → B(false)와 D(null)가 사라진다
    await tester.tap(find.text('세차'));
    await tester.pumpAndSettle();
    expect(find.text('B주유소'), findsNothing);
    expect(find.text('C주유소'), findsOneWidget);
    // 필터 후 조건에 맞는 곳이 없으면 안내
    await tester.tap(find.text('품질인증'));
    await tester.pumpAndSettle();
    expect(find.text('C주유소'), findsOneWidget);
    expect(find.text('유가정보 출처: 한국석유공사 오피넷'), findsOneWidget);
    expect(api.routeCalls, 1, reason: '정렬·필터는 서버를 다시 호출하지 않는다');

    // 상세 바텀시트
    await tester.tap(find.text('C주유소'));
    await tester.pumpAndSettle();
    expect(find.text('서울 강남구 테헤란로 1'), findsOneWidget);
    expect(find.text('휘발유'), findsOneWidget);
    expect(find.text('경유'), findsOneWidget);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await tester.tap(find.byTooltip('주소 복사'));
    await tester.pumpAndSettle();
    expect(copied, '서울 강남구 테헤란로 1');
    expect(find.text('네이버지도로 경유지 안내'), findsWidgets);
    expect(find.text('네이버지도로 주유소만 안내'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // 시트 닫기
    await tester.pumpAndSettle();

    // 경로 옵션 탭: 최단 거리는 새로 호출, 다시 추천 경로로 돌아오면 캐시 사용
    await tester.tap(find.text('최단 거리'));
    await tester.pumpAndSettle();
    expect(api.routePriorities, ['recommend', 'distance']);
    await tester.tap(find.text('추천 경로'));
    await tester.pumpAndSettle();
    expect(api.routeCalls, 2);

    // 최근 목적지 저장
    expect(c.read(favoritesProvider).recents.single.name, '강남역');

    // 결과 → 홈 → 설정
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('강남역'), findsOneWidget); // 최근 칩
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.text('주력 내비'), findsOneWidget);
    await tester.tap(find.text('TMAP'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).navi.id, 'tmap');
    await tester.tap(find.text('금액(원)'));
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).amountMode, AmountMode.krw);
    // 저장 확인(다음 실행에서 유지)
    expect(AppStore(await SharedPreferences.getInstance()).loadSettings().navi.id, 'tmap');
  });

  testWidgets('온보딩에서 잘못된 주유량은 다음으로 못 간다, 건너뛰기는 가능', (tester) async {
    await pumpApp(tester, api: FakeApi());
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '999');
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('1~200 사이 숫자를 입력해 주세요'), findsOneWidget);
    expect(find.text('주유량과 연비를 알려 주세요'), findsOneWidget);
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(find.text('위치 권한이 필요해요'), findsOneWidget);
    await tester.tap(find.text('나중에'));
    await tester.pumpAndSettle();
    expect(find.text('주변 3km 순이득 TOP 5'), findsOneWidget);
  });

  testWidgets('위치 권한이 없으면 홈은 주변 목록 대신 권한 안내를 보여준다', (tester) async {
    final api = FakeApi();
    final loc = FakeLocation(const LocationState(LocationStatus.denied));
    await pumpApp(tester, api: api, location: loc, prefsValues: onboarded);
    expect(find.text('현재 위치를 알아야 경로상 주유소를 찾을 수 있어요'), findsOneWidget);
    expect(api.nearbyCalls, 0);
    // 허용하면 주변 목록이 나온다
    loc.state = const LocationState(LocationStatus.granted, LatLng(37.5, 127.0));
    await tester.tap(find.text('위치 권한 허용'));
    await tester.pumpAndSettle();
    expect(find.text('A주유소'), findsOneWidget);
    expect(api.nearbyCalls, 1);
  });

  testWidgets('결과: 오류는 재시도 버튼, 성공하면 목록', (tester) async {
    final api = FakeApi()..routeError = ApiException('서버에 연결할 수 없어요. 네트워크를 확인해 주세요');
    await pumpApp(tester, api: api, prefsValues: {
      ...onboarded,
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    });
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.text('서버에 연결할 수 없어요. 네트워크를 확인해 주세요'), findsOneWidget);
    api.routeError = null;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('A주유소'), findsOneWidget);
    expect(api.routeCalls, 2);
  });

  testWidgets('결과: degraded 배너, 빈 결과, 순이득 모두 0 이하 안내', (tester) async {
    final api = FakeApi()..degraded = 'no_route';
    await pumpApp(tester, api: api, prefsValues: {
      ...onboarded,
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    });
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.textContaining('직선 기준'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    api
      ..degraded = null
      ..candidates = [cand('Z', name: 'Z주유소', net: -50), cand('Y', name: 'Y주유소', net: 0)];
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.text('경로상 주유소 가격 차이가 크지 않아요'), findsOneWidget);
    expect(find.text('최적 가성비'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    api.candidates = [];
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.text('경로상에 추천할 주유소가 없어요'), findsOneWidget);
    expect(find.text('유가정보 출처: 한국석유공사 오피넷'), findsOneWidget);
  });

  testWidgets('TMAP은 "주유소만 안내" 버튼으로 바뀌고 경유지 버튼이 없다', (tester) async {
    await pumpApp(tester, api: FakeApi(), prefsValues: {
      ...onboarded,
      'navi': 'tmap',
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    });
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.text('TMAP으로 주유소만 안내'), findsWidgets);
    expect(find.textContaining('경유지 안내'), findsNothing);
  });

  testWidgets('주요 버튼 높이는 56dp 이상', (tester) async {
    await pumpApp(tester, api: FakeApi());
    final h = tester.getSize(find.widgetWithText(FilledButton, '다음')).height;
    expect(h, greaterThanOrEqualTo(56));
  });

  testWidgets('필터로 모두 걸러지면 안내 문구, 해제하면 복귀', (tester) async {
    final api = FakeApi(candidates: [cand('A', name: 'A주유소', carwash: false), cand('B', name: 'B주유소')]);
    await pumpApp(tester, api: api, prefsValues: {
      ...onboarded,
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    });
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('세차'));
    await tester.pumpAndSettle();
    expect(find.text('조건에 맞는 주유소가 없어요. 필터를 해제해 보세요'), findsOneWidget);
    await tester.tap(find.text('세차'));
    await tester.pumpAndSettle();
    expect(find.text('A주유소'), findsOneWidget);
    expect(api.routeCalls, 1);
  });

  testWidgets('결과 로딩 중에는 스켈레톤', (tester) async {
    final api = FakeApi();
    await pumpApp(tester, api: api, prefsValues: {
      ...onboarded,
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    });
    await tester.tap(find.text('강남역'));
    await tester.pump(); // 응답 전
    expect(find.byKey(const ValueKey('skeleton')), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('skeleton')), findsNothing);
  });

  testWidgets('설정: 입력 중에는 저장·재조회하지 않고 입력을 마치면 저장', (tester) async {
    final api = FakeApi();
    final c = await pumpApp(tester, api: api, prefsValues: onboarded);
    expect(api.nearbyCalls, 1);
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, '1회 주유량 (L)');
    await tester.scrollUntilVisible(field, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(field, '3');
    await tester.enterText(field, '35');
    await tester.enterText(field, '35.5');
    await tester.pump();
    expect(c.read(settingsProvider).liters, 40, reason: '입력 중에는 저장하지 않는다');
    expect(api.nearbyCalls, 1);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(c.read(settingsProvider).liters, 35.5);
    // 잘못된 값은 오류를 보이고 저장하지 않는다
    await tester.enterText(field, '999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('1~200 사이 숫자'), findsOneWidget);
    expect(c.read(settingsProvider).liters, 35.5);
  });

  group('내비 실행', () {
    const recents = {
      'onboarding_done': true,
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    };

    testWidgets('카드 주 버튼: 주력 내비로 목적지 경유 안내', (tester) async {
      final navi = RecordingNavi();
      await pumpApp(tester, api: FakeApi(), prefsValues: recents, navi: navi);
      await tester.tap(find.text('강남역'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('카카오내비로 경유지 안내').first);
      await tester.pumpAndSettle();
      expect(navi.calls, hasLength(1));
      expect(navi.calls.single, (navi: Navi.kakao, station: 'A주유소', destination: '강남역', via: true));
    });

    testWidgets('다른 내비: 주력 내비를 뺀 목록에서 골라 같은 안내를 연다', (tester) async {
      final navi = RecordingNavi();
      await pumpApp(tester, api: FakeApi(), prefsValues: recents, navi: navi);
      await tester.tap(find.text('강남역'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('다른 내비').first);
      await tester.pumpAndSettle();
      expect(find.text('카카오내비로 경유지 안내'), findsWidgets); // 카드 버튼(시트 목록에는 없음)
      expect(find.text('TMAP으로 주유소만 안내'), findsOneWidget);
      await tester.tap(find.text('TMAP으로 주유소만 안내'));
      await tester.pumpAndSettle();
      expect(navi.calls.single, (navi: Navi.tmap, station: 'A주유소', destination: '강남역', via: true));
    });

    testWidgets('상세 시트: 경유지 안내와 주유소만 안내', (tester) async {
      final navi = RecordingNavi();
      await pumpApp(tester, api: FakeApi(), prefsValues: recents, navi: navi);
      await tester.tap(find.text('강남역'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('A주유소'));
      await tester.pumpAndSettle();
      final via = find.widgetWithText(FilledButton, '카카오내비로 경유지 안내').last;
      await tester.ensureVisible(via);
      await tester.tap(via);
      await tester.pumpAndSettle();
      final only = find.widgetWithText(OutlinedButton, '카카오내비로 주유소만 안내');
      await tester.ensureVisible(only);
      await tester.tap(only);
      await tester.pumpAndSettle();
      expect(navi.calls.map((c) => c.via), [true, false]);
    });

    testWidgets('미설치면 스토어를 열었다는 안내', (tester) async {
      final navi = RecordingNavi(NaviOutcome.storeOpened);
      await pumpApp(tester, api: FakeApi(), prefsValues: recents, navi: navi);
      await tester.tap(find.text('강남역'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('카카오내비로 경유지 안내').first);
      await tester.pump();
      expect(find.text('카카오내비 앱이 설치되어 있지 않아 스토어를 열었어요'), findsOneWidget);
    });

    testWidgets('홈 주변 목록 상세: 목적지가 없어 주유소만 안내', (tester) async {
      final navi = RecordingNavi();
      await pumpApp(tester, api: FakeApi(), prefsValues: {'onboarding_done': true}, navi: navi);
      await tester.tap(find.text('A주유소'));
      await tester.pumpAndSettle();
      expect(find.textContaining('경유지 안내'), findsNothing);
      await tester.tap(find.text('카카오내비로 주유소만 안내'));
      await tester.pumpAndSettle();
      expect(navi.calls.single, (navi: Navi.kakao, station: 'A주유소', destination: null, via: false));
    });
  });
}
