import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/api.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';
import 'package:oilpick/core/models.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/features/search/search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// DESIGN 7.5·13장 D3 검색 기준: 홈 검색창과 같은 입력칸(높이 56, 테두리 없음),
/// 결과 행에 위치 아이콘 없음(집·회사·최근만 아이콘), 로딩은 행 스켈레톤,
/// 결과가 보이는 상태에서 더 입력해도 이전 결과가 사라지지 않음, 8.2 형식의 안내.
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFont.family);
  for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

/// 응답을 gate가 열릴 때까지 붙잡을 수 있는 가짜 API.
class _GatedApi extends FakeApi {
  Completer<void>? gate;
  Object? placesError;
  List<Place> list = const [
    Place(name: '강남역', address: '서울 강남구 강남대로 396', lat: 37.498, lng: 127.027),
    Place(name: '강남구청', address: '서울 강남구 학동로 426', lat: 37.517, lng: 127.047),
  ];

  @override
  Future<List<Place>> places(String query, {LatLng? near}) async {
    placeCalls++;
    if (gate != null) await gate!.future;
    if (placesError != null) throw placesError!;
    return list;
  }
}

Future<void> _pump(
  WidgetTester tester,
  FakeApi api, {
  double w = 360,
  double h = 740,
  double textScale = 1.0,
  Map<String, Object> prefs = const {},
  SearchPurpose purpose = SearchPurpose.destination,
}) async {
  const dpr = 3.0;
  tester.view.physicalSize = Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = const FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'onboarding_done': true, ...prefs});
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiProvider.overrideWithValue(api),
      locationServiceProvider.overrideWithValue(FakeLocation()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: buildAppTheme(), home: SearchScreen(purpose: purpose)),
  ));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump(const Duration(milliseconds: 350));
}

const _recents =
    '[{"name":"수원시청","address":"경기 수원시 팔달구 효원로 241","lat":37.26,"lng":127.03},{"name":"김포공항","address":"서울 강서구 하늘길 112","lat":37.56,"lng":126.8}]';
const _home = '{"name":"망원역","address":"","lat":37.55,"lng":126.9}';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('입력칸은 높이 56이고, 결과 행에는 위치 아이콘이 없다', (tester) async {
    await _pump(tester, _GatedApi());
    expect(tester.getSize(find.byType(TextField)).height, AppSize.button);
    expect(find.text('장소·주소를 검색하세요'), findsOneWidget);
    await _type(tester, '강남');
    await tester.pumpAndSettle();
    expect(find.text('강남역'), findsOneWidget);
    expect(find.text('서울 강남구 강남대로 396'), findsOneWidget);
    expect(find.byIcon(Icons.place_outlined), findsNothing);
    expect(find.byIcon(Icons.history), findsNothing);
    final row = tester.getSize(find.ancestor(of: find.text('강남역'), matching: find.byType(InkWell)).first);
    expect(row.height, greaterThanOrEqualTo(AppSize.button));
  });

  testWidgets('입력 전: 집·회사·최근에만 아이콘, 묶음 제목 "최근 목적지"', (tester) async {
    await _pump(tester, _GatedApi(), prefs: {'recents': _recents, 'fav_home': _home});
    expect(find.text('집'), findsOneWidget);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(find.text('최근 목적지'), findsOneWidget);
    expect(find.byIcon(Icons.history), findsNWidgets(2));
    expect(find.byIcon(Icons.place_outlined), findsNothing);
  });

  testWidgets('첫 검색의 로딩은 행 스켈레톤(스피너 없음)', (tester) async {
    final api = _GatedApi()..gate = Completer<void>();
    await _pump(tester, api);
    await _type(tester, '강남');
    expect(find.byKey(const ValueKey('skeleton')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    api.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('skeleton')), findsNothing);
    expect(find.text('강남역'), findsOneWidget);
  });

  testWidgets('결과가 보이는 상태에서 더 입력해도 이전 결과가 남고, 새 결과로 바뀐다', (tester) async {
    final api = _GatedApi();
    await _pump(tester, api);
    await _type(tester, '강남');
    await tester.pumpAndSettle();
    expect(find.text('강남역'), findsOneWidget);

    api.gate = Completer<void>();
    api.list = const [Place(name: '강남역 2호선', address: '서울 강남구 강남대로 396', lat: 37.498, lng: 127.027)];
    await _type(tester, '강남역');
    expect(find.byKey(const ValueKey('skeleton')), findsNothing, reason: '이전 결과를 둔 채 기다린다');
    expect(find.text('강남구청'), findsOneWidget);
    api.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('강남역 2호선'), findsOneWidget);
    expect(find.text('강남구청'), findsNothing);
  });

  testWidgets('결과 없음은 문장만(버튼 없음), 실패는 다시 시도 버튼', (tester) async {
    final api = _GatedApi()..list = const [];
    await _pump(tester, api);
    await _type(tester, '없는곳');
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없어요'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(tester.getTopLeft(find.text('검색 결과가 없어요')).dx, AppSpace.gutter, reason: '왼쪽 정렬');

    api.placesError = ApiException('서버에 연결할 수 없어요. 네트워크를 확인해 주세요');
    await _type(tester, '강남');
    await tester.pumpAndSettle();
    expect(find.text('서버에 연결할 수 없어요. 네트워크를 확인해 주세요'), findsOneWidget);
    final before = api.placeCalls;
    api.placesError = null;
    api.list = const [Place(name: '강남역', address: '서울', lat: 37.5, lng: 127.0)];
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(api.placeCalls, before + 1);
    expect(find.text('강남역'), findsOneWidget);
  });

  testWidgets('입력 전 목록이 비면 안내 문장', (tester) async {
    await _pump(tester, _GatedApi());
    expect(find.text('가고 싶은 곳을 검색해 보세요'), findsOneWidget);
  });

  for (final (w, h, scale) in [(360.0, 740.0, 1.3), (320.0, 640.0, 1.3), (360.0, 740.0, 2.0)]) {
    testWidgets('글자 $scale배 ${w.toInt()}×${h.toInt()}에서 overflow 없음', (tester) async {
      final api = _GatedApi()
        ..list = [
          for (var i = 0; i < 6; i++)
            Place(
              name: '아주아주긴이름의장소명이 계속 이어지는 곳 $i',
              address: '서울특별시 강남구 테헤란로 아주 긴 주소 길 ${i * 100 + 1}번지 지하 2층',
              lat: 37.5,
              lng: 127.0,
            ),
        ];
      await _pump(tester, api, w: w, h: h, textScale: scale, prefs: {'recents': _recents, 'fav_home': _home});
      expect(tester.takeException(), isNull);
      await _type(tester, '강남');
      expect(tester.takeException(), isNull, reason: '스켈레톤');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
