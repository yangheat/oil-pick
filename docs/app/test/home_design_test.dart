import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/features/home/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// DESIGN 7.2·13장 D3 홈 기준: 순위 숫자, "왕복 약 N" 문구(홈에는 "우회"가 없다),
/// 1위는 딱지만(상자 없음), 칩은 한 줄 가로 스크롤, 글자 1.3배·큰 글자에서 overflow 없음.
/// 글자 폭이 결과를 좌우하므로 번들 글꼴을 직접 읽는다(DECISIONS 2026-11-21 D1).
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFont.family);
  for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

Future<void> _pumpHome(
  WidgetTester tester,
  FakeApi api, {
  double w = 360,
  double h = 740,
  double textScale = 1.0,
  Map<String, Object> prefs = const {},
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
    child: MaterialApp(theme: buildAppTheme(), home: const HomeScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('순위 숫자 1~5, "현위치에서 약" 문구, 홈에는 "우회"·"절약"이 없다', (tester) async {
    final api = FakeApi(candidates: [
      for (var i = 0; i < 5; i++) cand('S$i', name: 'S$i주유소', price: 1600 + i, detourM: 700 + i * 100, net: 2000 - i),
    ]);
    await _pumpHome(tester, api, h: 2000);
    for (final n in ['1', '2', '3', '4', '5']) {
      expect(find.text(n), findsOneWidget, reason: '순위 $n');
    }
    expect(find.textContaining('현위치에서 약'), findsNWidgets(5));
    expect(find.textContaining('우회'), findsNothing);
    expect(find.textContaining('절약'), findsNothing);
    // 1위는 딱지만, 상자는 없다.
    expect(find.text('최적 가성비'), findsOneWidget);
    expect(find.byKey(const ValueKey('best-box')), findsNothing);
    // 순위 숫자와 가격은 같은 줄(1위에 딱지가 붙어도).
    for (final (n, price) in [('1', '1,600'), ('2', '1,601')]) {
      final dy = tester.getTopLeft(find.text(n)).dy - tester.getTopLeft(find.textContaining(price, findRichText: true)).dy;
      expect(dy.abs(), lessThan(2), reason: '순위 $n');
    }
    // 내비 버튼 없음.
    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('검색창은 높이 56, 칩은 한 줄(최근 목적지는 아이콘 없음)', (tester) async {
    await _pumpHome(tester, FakeApi(), prefs: {
      'recents': '[{"name":"강남역","address":"","lat":37.498,"lng":127.027}]',
    });
    final search = find.ancestor(of: find.text('어디로 가세요?'), matching: find.byType(Container)).first;
    expect(tester.getSize(search).height, AppSize.button);
    final chipTops = {for (final c in find.byType(ActionChip).evaluate()) tester.getTopLeft(find.byWidget(c.widget)).dy};
    expect(chipTops.length, 1, reason: '칩이 한 줄에 있다');
  });

  for (final (w, h, scale) in [(360.0, 740.0, 1.3), (320.0, 640.0, 1.3), (360.0, 740.0, 2.0)]) {
    testWidgets('글자 $scale배 ${w.toInt()}×${h.toInt()}에서 overflow 없음', (tester) async {
      final api = FakeApi(candidates: [
        cand('A', name: '한남대로제일셀프주유소(주)서울본점', price: 12345, detourM: 12300, net: 2553),
        cand('B', name: 'B주유소', price: 1629, detourM: 1200, verified: false, detourS: null, net: 1720),
        cand('C', name: '아주아주긴이름의고속도로휴게소주유소상행선', price: 1641, detourM: 600, net: 1240),
      ]);
      await _pumpHome(tester, api, w: w, h: h, textScale: scale);
      expect(tester.takeException(), isNull);
      final list = find.byWidgetPredicate((x) => x is Scrollable && x.axisDirection == AxisDirection.down).first;
      for (var i = 0; i < 8; i++) {
        await tester.drag(list, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('360×740 첫 화면에 검색창과 TOP 목록의 1위 가격이 보인다', (tester) async {
    await _pumpHome(tester, FakeApi());
    final bottom = 740.0 - 48; // 내비게이션 바 위
    expect(tester.getBottomLeft(find.text('어디로 가세요?')).dy, lessThan(bottom));
    expect(tester.getBottomLeft(find.textContaining('1,615', findRichText: true)).dy, lessThan(bottom));
    expect(tester.getBottomLeft(find.textContaining('1,590', findRichText: true)).dy, lessThan(bottom), reason: '2위 가격까지');
  });
}
