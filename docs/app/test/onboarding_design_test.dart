import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/features/onboarding/onboarding_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// DESIGN 7.4·13장 D3 온보딩 기준: AppBar 없이 3칸 진행 막대(낭독기 라벨 "시작하기 n/3")와 뒤로,
/// 질문 28/800, 큰 선택 행(64), 하단 먹색 56dp 버튼 하나와 글자 버튼 "나중에", 글자 확대에서 overflow 없음.
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFont.family);
  for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

late FakeLocation _loc;

Future<ProviderContainer> _pump(WidgetTester tester, {double w = 360, double h = 740, double textScale = 1.0}) async {
  const dpr = 3.0;
  tester.view.physicalSize = Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = const FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({});
  final sp = await SharedPreferences.getInstance();
  _loc = FakeLocation();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiProvider.overrideWithValue(FakeApi()),
      locationServiceProvider.overrideWithValue(_loc),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: buildAppTheme(), home: const OnboardingScreen()),
  ));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.text('다음'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  testWidgets('AppBar 없음, 진행 막대 3칸(낭독기 라벨), 첫 단계에는 뒤로 없음, 질문은 28/800', (tester) async {
    await _pump(tester);
    expect(find.byType(AppBar), findsNothing);
    expect(find.bySemanticsLabel('시작하기 1/3'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    final q = tester.widget<Text>(find.text('주로 쓰는 내비를 골라 주세요'));
    expect(q.style!.fontSize, 28);
    expect(q.style!.fontWeight, AppFont.heavy);
    // 선택 행은 높이 64 이상, 하단 버튼은 56dp.
    final row = tester.getSize(find.ancestor(of: find.text('카카오내비'), matching: find.byType(InkWell)).first);
    expect(row.height, greaterThanOrEqualTo(64));
    expect(tester.getSize(find.widgetWithText(FilledButton, '다음')).height, AppSize.button);
  });

  testWidgets('단계마다 진행 막대 라벨이 바뀌고, 뒤로는 48dp이며 이전 선택을 유지한다', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('네이버지도'));
    await tester.pump();
    await _next(tester);
    expect(find.bySemanticsLabel('시작하기 2/3'), findsOneWidget);
    expect(find.text('어떤 기름을 넣나요?'), findsOneWidget);
    expect(tester.getSize(find.byTooltip('뒤로')).height, greaterThanOrEqualTo(AppSize.touch));
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.text('주로 쓰는 내비를 골라 주세요'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget); // 선택된 행의 체크 하나
  });

  testWidgets('위치 권한 단계: 문장만, 아이콘·그림 없음, "서버에 저장하지 않아요" 800, 나중에는 글자 버튼', (tester) async {
    final c = await _pump(tester);
    await _next(tester);
    await _next(tester);
    expect(find.bySemanticsLabel('시작하기 3/3'), findsOneWidget);
    expect(find.text('위치 권한이 필요해요'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.check), findsNothing);
    final rich = tester.widget<RichText>(find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('서버에 저장하지 않아요')));
    final heavy = <String>[];
    rich.text.visitChildren((s) {
      if (s is TextSpan && s.style?.fontWeight == AppFont.heavy && s.text != null) heavy.add(s.text!);
      return true;
    });
    expect(heavy, ['서버에 저장하지 않아요']);
    expect(tester.getSize(find.widgetWithText(FilledButton, '위치 권한 허용')).height, AppSize.button);
    expect(find.widgetWithText(TextButton, '나중에'), findsOneWidget);
    expect(tester.getSize(find.widgetWithText(TextButton, '나중에')).height, greaterThanOrEqualTo(AppSize.touch));
    await tester.tap(find.text('나중에'));
    await tester.pumpAndSettle();
    expect(_loc.requests, 0);
    expect(c.read(settingsProvider).onboardingDone, isTrue);
  });

  for (final (w, h, scale) in [(360.0, 740.0, 1.3), (320.0, 640.0, 1.3), (360.0, 740.0, 2.0), (320.0, 640.0, 2.0)]) {
    testWidgets('글자 $scale배 ${w.toInt()}×${h.toInt()}에서 세 단계 모두 overflow 없음, 하단 버튼이 화면 안', (tester) async {
      await _pump(tester, w: w, h: h, textScale: scale);
      expect(tester.takeException(), isNull);
      expect(tester.getBottomLeft(find.widgetWithText(FilledButton, '다음')).dy, lessThanOrEqualTo(h));
      await _next(tester);
      expect(tester.takeException(), isNull);
      await _next(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getBottomLeft(find.widgetWithText(FilledButton, '위치 권한 허용')).dy, lessThanOrEqualTo(h));
      expect(tester.getBottomLeft(find.widgetWithText(TextButton, '나중에')).dy, lessThanOrEqualTo(h));
    });
  }
}
