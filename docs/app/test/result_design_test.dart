import 'dart:io';
import 'dart:ui' show AccessibilityFeatures;

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';
import 'package:oilpick/core/models.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/core/widgets.dart';
import 'package:oilpick/features/result/candidate_card.dart';
import 'package:oilpick/features/result/result_logic.dart';
import 'package:oilpick/features/result/result_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// DESIGN 11.3·13장 D2 완료 기준: 1위 후보만 상자 모양, 글자 1.3배에서 overflow 없음,
/// 360×740dp 첫 화면에 1위 후보 전체와 2위의 가격, 결과 모션 규칙(8.3).
///
/// 테스트 환경은 기본으로 번들 글꼴을 읽지 않고 모든 글자를 같은 폭의 대체 글꼴로 그린다
/// (DECISIONS 2026-11-21 D1). 글자 폭이 결과를 좌우하는 검사라 Wanted Sans를 직접 읽는다.
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFont.family);
  for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

const _dest = Place(name: '강남역', address: '', lat: 37.498, lng: 127.027);

/// [w]×[h]dp 화면(상태 표시줄 24dp, 내비게이션 바 48dp 포함)에 결과 화면을 띄운다.
Future<void> _pumpResult(
  WidgetTester tester,
  FakeApi api, {
  double w = 360,
  double h = 740,
  double textScale = 1.0,
  Place destination = _dest,
  bool settle = true,
}) async {
  const dpr = 3.0;
  tester.view.physicalSize = Size(w * dpr, h * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = const FakeViewPadding(top: 24 * dpr, bottom: 48 * dpr);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  SharedPreferences.setMockInitialValues({'onboarding_done': true});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      apiProvider.overrideWithValue(api),
      locationServiceProvider.overrideWithValue(FakeLocation()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(theme: buildAppTheme(), home: ResultScreen(destination: destination)),
  ));
  if (settle) await tester.pumpAndSettle();
}

Finder get _list => find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first;

/// 목록을 끝까지 내리며 모든 행을 그려 overflow가 없는지 본다.
Future<void> _scrollThrough(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.drag(_list, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

/// 긴 이름·큰 숫자·미검증 우회 같은 넓은 경우를 섞은 후보.
List<Candidate> _wide() => [
      cand('A', name: '한남대로제일셀프주유소(주)서울본점', price: 12345, detourM: 12300, detourS: 1260, net: 2553),
      cand('B', name: 'B주유소', price: 1629, detourM: 1200, verified: false, detourS: null, net: 1720),
      cand('C', name: '아주아주긴이름의고속도로휴게소주유소상행선', price: 1641, detourM: 600, detourS: 100, net: 1240),
      cand('D', name: 'D주유소', price: 1648, detourM: 50, detourS: 10, net: 980),
    ];

int _filledButtons(WidgetTester tester) => find.byType(FilledButton).evaluate().length;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  group('1위 후보만 상자 모양(DESIGN 7.1)', () {
    testWidgets('추천순: 서버 1위만 상자, 채워진 버튼은 하나', (tester) async {
      await _pumpResult(tester, FakeApi(), h: 2000);
      final box = find.byKey(const ValueKey('best-box'));
      expect(box, findsOneWidget);
      expect(find.descendant(of: box, matching: find.text('A주유소')), findsOneWidget);
      expect(find.descendant(of: box, matching: find.text('최적 가성비')), findsOneWidget);
      expect(find.descendant(of: box, matching: find.byType(FilledButton)), findsOneWidget);
      expect(_filledButtons(tester), 1);
      expect(find.byType(OutlinedButton), findsNWidgets(3));
      // 내비 버튼 56dp 이상(SPEC 8.1), "다른 내비"·탭·정렬의 터치 영역 48dp 이상(DESIGN 10장).
      for (final b in [...find.byType(FilledButton).evaluate(), ...find.byType(OutlinedButton).evaluate()]) {
        expect(b.size!.height, greaterThanOrEqualTo(AppSize.button));
      }
      for (final b in find.byType(TextButton).evaluate()) {
        expect(b.size!.height, greaterThanOrEqualTo(AppSize.touch));
      }
      for (final label in ['추천 경로', '최단 거리', '추천순', '최저가순', '최소 우회순']) {
        final tap = find.ancestor(of: find.text(label), matching: find.byType(InkWell)).first;
        expect(tester.getSize(tap).height, greaterThanOrEqualTo(AppSize.touch), reason: label);
      }
      // 상자 테두리는 ink 2.
      final deco = tester.widget<Container>(box).decoration! as BoxDecoration;
      expect((deco.border! as Border).top, const BorderSide(color: AppColors.ink, width: AppStroke.strong));
    });

    testWidgets('최저가순: 상자 없음, 딱지는 1위 후보를 따라가고 채워진 버튼은 맨 위 행', (tester) async {
      await _pumpResult(tester, FakeApi(), h: 2000);
      await tester.tap(find.text('최저가순'));
      await tester.pump(); // 정렬은 모션 없이 즉시(8.3)
      expect(find.byKey(const ValueKey('best-box')), findsNothing);
      final tagged = find.ancestor(of: find.text('최적 가성비'), matching: find.byType(CandidateCard));
      expect(tester.widget<CandidateCard>(tagged).candidate.stationId, 'A');
      expect(_filledButtons(tester), 1);
      final top = find.ancestor(of: find.byType(FilledButton), matching: find.byType(CandidateCard));
      expect(tester.widget<CandidateCard>(top).candidate.stationId, 'B', reason: '최저가 B가 맨 위');
    });

    testWidgets('순이득이 모두 0 이하: 상자·딱지 없음, 첫 행만 채운 버튼', (tester) async {
      final api = FakeApi(candidates: [cand('Z', name: 'Z주유소', net: -50), cand('Y', name: 'Y주유소', net: 0)]);
      await _pumpResult(tester, api);
      expect(find.byKey(const ValueKey('best-box')), findsNothing);
      expect(find.text('최적 가성비'), findsNothing);
      expect(_filledButtons(tester), 1);
      final top = find.ancestor(of: find.byType(FilledButton), matching: find.byType(CandidateCard));
      expect(tester.widget<CandidateCard>(top).candidate.stationId, 'Z');
    });
  });

  group('글자 1.3배에서 overflow 없음(DESIGN 10장, 실제 글꼴)', () {
    for (final (w, h) in [(360.0, 740.0), (320.0, 640.0)]) {
      testWidgets('$w×$h: 결과 목록, 긴 이름·5자리 가격·미검증 우회·degraded 배너', (tester) async {
        final api = FakeApi(candidates: _wide())..degraded = 'no_route';
        await _pumpResult(tester, api, w: w, h: h, textScale: 1.3,
            destination: const Place(name: '서울특별시 강남구 테헤란로 아주 긴 목적지 이름', address: '', lat: 37.5, lng: 127.0));
        expect(tester.takeException(), isNull);
        await _scrollThrough(tester);
        await tester.tap(find.text('최소 우회순'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('$w×$h: 로딩 스켈레톤과 빈 결과', (tester) async {
        await _pumpResult(tester, FakeApi(candidates: []), w: w, h: h, textScale: 1.3, settle: false);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tester.pumpAndSettle();
        expect(find.text('경로상에 추천할 주유소가 없어요'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('번들 글꼴이 실제로 쓰였다(같은 글자 수라도 폭이 다르다)', (tester) async {
      await _pumpResult(tester, FakeApi());
      // 대체 글꼴은 모든 글자 폭이 같아서 "1"과 "W"의 폭이 같다. 번들 글꼴이면 다르다.
      double width(String s) {
        final tp = TextPainter(text: TextSpan(text: s, style: AppText.body), textDirection: TextDirection.ltr)..layout();
        return tp.width;
      }
      expect(width('iiii'), lessThan(width('WWWW')));
    });
  });

  testWidgets('360×740dp 첫 화면: 스크롤 없이 1위 후보 전체와 2위의 가격이 보인다(13장 D2)', (tester) async {
    await _pumpResult(tester, FakeApi());
    final bottom = tester.view.physicalSize.height / tester.view.devicePixelRatio -
        tester.view.padding.bottom / tester.view.devicePixelRatio;
    final box = tester.getRect(find.byKey(const ValueKey('best-box')));
    expect(box.top, greaterThan(0));
    expect(box.bottom, lessThanOrEqualTo(bottom), reason: '1위 상자 아래끝 ${box.bottom} / 화면 $bottom');
    final secondPrice = find.descendant(of: find.byKey(const ValueKey('B')), matching: find.byType(PriceText));
    final p = tester.getRect(secondPrice);
    expect(p.bottom, lessThanOrEqualTo(bottom), reason: '2위 가격 아래끝 ${p.bottom} / 화면 $bottom');
    // 상단(뒤로~정렬 줄)은 190dp 이하(7.1). 상태 표시줄 24dp를 뺀다.
    final header = tester.getRect(find.byType(UnderlineTabs<SortMode>)).bottom - 24;
    expect(header, lessThanOrEqualTo(190), reason: '상단 높이 $header');
  });

  group('결과 모션(DESIGN 8.3)', () {
    testWidgets('결과가 나타날 때만 올라오고, 정렬을 바꿀 때는 즉시', (tester) async {
      await _pumpResult(tester, FakeApi(), settle: false);
      await tester.pump(); // 위치
      await tester.pump(); // 응답
      await tester.pump(const Duration(milliseconds: 16));
      double opacityOf(String name) => tester
          .widget<Opacity>(find.ancestor(of: find.text(name), matching: find.byType(Opacity)).first)
          .opacity;
      expect(opacityOf('A주유소'), lessThan(1));
      expect(opacityOf('A주유소'), greaterThan(opacityOf('C주유소')), reason: '맨 위가 먼저');
      await tester.pumpAndSettle();
      expect(opacityOf('C주유소'), 1);

      await tester.tap(find.text('최저가순'));
      await tester.pump();
      expect(opacityOf('B주유소'), 1);
      expect(opacityOf('A주유소'), 1);
    });

    testWidgets('모션 줄이기 설정이면 처음부터 끝난 상태', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const _NoMotion();
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await _pumpResult(tester, FakeApi(), settle: false);
      await tester.pump();
      await tester.pump();
      final o = tester.widget<Opacity>(find.ancestor(of: find.text('C주유소'), matching: find.byType(Opacity)).first);
      expect(o.opacity, 1);
    });
  });
}

class _NoMotion implements AccessibilityFeatures {
  const _NoMotion();
  @override
  bool get disableAnimations => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => false;
}
