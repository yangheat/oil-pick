import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/config.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';
import 'package:oilpick/core/models.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/features/search/search_screen.dart';
import 'package:oilpick/features/settings/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// DESIGN 7.6·13장 D3 설정 기준: 묶음 제목 `label` `inkSub`, 선택 행 높이 56, 집·회사 행(값과 화살표, 56),
/// 맨 아래 오피넷 출처 `caption`, 앱 버전·광고 제거·약관 없음(M5·M6), 글자 확대에서 overflow 없음.
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFont.family);
  for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

Future<ProviderContainer> _pump(WidgetTester tester,
    {double w = 360, double h = 740, double textScale = 1.0, Map<String, Object> prefs = const {}}) async {
  const dpr = 3.0;
  tester.view.physicalSize = Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = const FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiProvider.overrideWithValue(FakeApi()),
      locationServiceProvider.overrideWithValue(FakeLocation()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: buildAppTheme(), home: const SettingsScreen()),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('묶음 제목 label inkSub, 선택 행·집·회사 행 높이 56, 출처 caption, 버전·구매·약관 없음', (tester) async {
    await _pump(tester);
    for (final g in ['주력 내비', '유종']) {
      final t = tester.widget<Text>(find.text(g));
      expect(t.style!.fontSize, AppText.label.fontSize, reason: g);
      expect(t.style!.color, AppColors.inkSub, reason: g);
    }
    for (final label in ['카카오내비', '휘발유']) {
      final row = tester.getSize(find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first);
      expect(row.height, AppSize.button, reason: label);
    }
    await tester.scrollUntilVisible(find.text(defaultSourceNotice), 200, scrollable: find.byType(Scrollable).first);
    final t = tester.widget<Text>(find.text('자주 가는 곳'));
    expect(t.style!.color, AppColors.inkSub);
    for (final label in ['집', '회사']) {
      final row = tester.getSize(find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first);
      expect(row.height, AppSize.button, reason: label);
    }
    expect(find.text('설정 안 함'), findsNWidgets(2));
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(2));
    final src = tester.widget<Text>(find.text(defaultSourceNotice));
    expect(src.style!.fontSize, AppText.caption.fontSize);
    expect(find.textContaining('버전'), findsNothing);
    expect(find.textContaining('광고'), findsNothing); // M5에서 광고 제거 행이 들어오면 이 줄을 고친다
    expect(find.text('정보'), findsNothing);
    expect(find.text('주유량·연비'), findsNothing);
  });

  testWidgets('집 행을 누르면 집 주소 설정 검색 화면, 고르면 이름이 보이고 저장된다', (tester) async {
    final c = await _pump(tester);
    await tester.scrollUntilVisible(find.text(defaultSourceNotice), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('집'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.text('집 주소 설정'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '강남');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('강남역'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    final home = c.read(favoritesProvider).home;
    expect(home, isNotNull);
    expect(find.text(home!.name), findsOneWidget);
    expect(find.text('설정 안 함'), findsOneWidget); // 회사만 남음
  });

  testWidgets('내비·유종 선택은 저장되고 선택 행 체크는 묶음마다 하나', (tester) async {
    final c = await _pump(tester);
    expect(find.byIcon(Icons.check), findsNWidgets(2));
    await tester.tap(find.text('경유'));
    await tester.pump();
    expect(c.read(settingsProvider).fuel, Fuel.diesel);
    expect(find.byIcon(Icons.check), findsNWidgets(2));
  });

  for (final (w, h, scale) in [(360.0, 740.0, 1.3), (320.0, 640.0, 1.3), (360.0, 740.0, 2.0), (320.0, 640.0, 2.0)]) {
    testWidgets('글자 $scale배 ${w.toInt()}×${h.toInt()}에서 overflow 없음, 끝까지 스크롤하면 출처가 보임', (tester) async {
      await _pump(tester, w: w, h: h, textScale: scale);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(find.text(defaultSourceNotice), 200, scrollable: find.byType(Scrollable).first);
      expect(tester.takeException(), isNull);
      expect(find.text(defaultSourceNotice), findsOneWidget);
    });
  }
}
