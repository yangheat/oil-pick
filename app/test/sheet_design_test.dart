import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oilpick/core/design/theme.dart';
import 'package:oilpick/core/design/tokens.dart';
import 'package:oilpick/core/models.dart';
import 'package:oilpick/core/providers.dart';
import 'package:oilpick/features/detail/station_sheet.dart';
import 'package:oilpick/features/result/result_logic.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

/// DESIGN 7.3·13장 D3 상세 시트 기준: 브랜드 한글 이름(표에 없는 코드는 숨김), 우회·왕복 문장,
/// 세차·품질인증(true만), 검색 유종 행만 굵게, 주소 줄 48dp, 버튼 56dp, 큰 글자에서 overflow 없음.
Future<void> _loadFonts() async {
  final loader = FontLoader(AppFont.family);
  for (final f in ['WantedSans-Regular.ttf', 'WantedSans-ExtraBold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(bytes.buffer.asByteData()));
  }
  await loader.load();
}

Candidate _cand({String brand = 'SKE', bool? carwash, bool? kpetro}) {
  final c = cand('A', name: 'A주유소', detourM: 350, detourS: 60, carwash: carwash, kpetro: kpetro);
  return Candidate(
    stationId: c.stationId,
    name: c.name,
    brand: brand,
    lat: c.lat,
    lng: c.lng,
    price: c.price,
    priceUpdatedAt: c.priceUpdatedAt,
    detourM: c.detourM,
    detourS: c.detourS,
    detourVerified: c.detourVerified,
    grossSaving: c.grossSaving,
    netSaving: c.netSaving,
    isSelf: c.isSelf,
    hasCarwash: carwash,
    isKpetro: kpetro,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Candidate c, {
  Place? destination,
  LatLng? from,
  FakeApi? api,
  double w = 360,
  double h = 740,
  double textScale = 1.0,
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
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(sp),
      apiProvider.overrideWithValue(api ?? FakeApi()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: StationSheet(candidate: c, destination: destination, from: from)),
    ),
  ));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

const _dest = Place(name: '강남역', address: '', lat: 37.498, lng: 127.027);

class _FailApi extends FakeApi {
  @override
  Future<StationDetail> station(String id) async => throw Exception('boom');
}

class _SlowApi extends FakeApi {
  final done = Completer<void>();

  @override
  Future<StationDetail> station(String id) async {
    await done.future;
    return super.station(id);
  }
}

void main() {
  setUpAll(_loadFonts);

  group('브랜드 이름(오피넷 코드표)', () {
    test('표의 10개 코드는 한글 이름, 표에 없는 코드·빈 값은 null', () {
      expect(brandName('SKE'), 'SK에너지');
      expect(brandName('GSC'), 'GS칼텍스');
      expect(brandName('HDO'), '현대오일뱅크');
      expect(brandName('SOL'), 'S-OIL');
      expect(brandName('RTE'), '자영알뜰');
      expect(brandName('RTX'), '고속도로알뜰');
      expect(brandName('NHO'), '농협알뜰');
      expect(brandName('ETC'), '자가상표');
      expect(brandName('E1G'), 'E1');
      expect(brandName('SKG'), 'SK가스');
      expect(brandName('ZZZ'), isNull);
      expect(brandName(''), isNull);
    });

    test('목록 문구: 모르는 코드면 브랜드와 구분점을 같이 뺀다', () {
      final now = DateTime(2026, 11, 20, 9, 30);
      expect(brandUpdatedText(_cand(brand: 'SOL'), now), 'S-OIL · 3시간 전 갱신');
      expect(brandUpdatedText(_cand(brand: 'ZZZ'), now), '3시간 전 갱신');
      expect(brandUpdatedText(_cand(brand: ''), now), '3시간 전 갱신');
    });

    test('세차·품질인증은 true인 것만', () {
      expect(extrasText(_cand(carwash: true, kpetro: true)), '세차 · 품질인증');
      expect(extrasText(_cand(carwash: true, kpetro: false)), '세차');
      expect(extrasText(_cand(carwash: null, kpetro: true)), '품질인증');
      expect(extrasText(_cand(carwash: false, kpetro: null)), isNull);
    });
  });

  group('상세 시트', () {
    testWidgets('목적지가 있으면 우회 문장, 브랜드는 한글 이름', (tester) async {
      await _pump(tester, _cand(carwash: true), destination: _dest);
      expect(find.text('SK에너지'), findsOneWidget);
      expect(find.text('SKE'), findsNothing);
      expect(find.textContaining('우회 +350m'), findsOneWidget);
      expect(find.textContaining('현위치에서'), findsNothing);
      expect(find.text('세차'), findsOneWidget);
    });

    testWidgets('홈에서 연 시트(목적지 없음)는 현위치에서의 직선거리, "우회"는 없다', (tester) async {
      // 후보 위치(37.5, 127.0)에서 북쪽으로 0.01도(약 1.1km) 떨어진 현위치.
      await _pump(tester, _cand(), from: const LatLng(37.51, 127.0));
      expect(find.text('현위치에서 약 1.1km'), findsOneWidget);
      expect(find.textContaining('우회'), findsNothing);
      expect(find.textContaining('경유지 안내'), findsNothing);
      expect(find.text('카카오내비로 주유소만 안내'), findsOneWidget);
    });

    testWidgets('표에 없는 브랜드 코드는 화면에 나오지 않는다', (tester) async {
      await _pump(tester, _cand(brand: 'ZZZ'), destination: _dest);
      expect(find.text('ZZZ'), findsNothing);
    });

    testWidgets('세차·품질인증이 모두 없으면 그 줄을 만들지 않는다', (tester) async {
      await _pump(tester, _cand(carwash: false, kpetro: null), destination: _dest);
      expect(find.textContaining('세차'), findsNothing);
      expect(find.textContaining('품질인증'), findsNothing);
    });

    testWidgets('검색한 유종 행만 800 굵기, 가격은 오른쪽 정렬', (tester) async {
      await _pump(tester, _cand(), destination: _dest); // 기본 유종 휘발유
      expect(tester.widget<Text>(find.text('휘발유')).style!.fontWeight, AppFont.heavy);
      expect(tester.widget<Text>(find.text('경유')).style!.fontWeight, AppFont.regular);
      final gas = tester.getTopRight(find.textContaining('1,615'));
      final diesel = tester.getTopRight(find.textContaining('1,500'));
      expect(gas.dx, closeTo(diesel.dx, 0.5));
    });

    testWidgets('주소 줄은 터치 영역 48dp 이상, 버튼은 56dp', (tester) async {
      await _pump(tester, _cand(), destination: _dest);
      final row = find.ancestor(of: find.text('서울 강남구 테헤란로 1'), matching: find.byType(InkWell)).first;
      expect(tester.getSize(row).height, greaterThanOrEqualTo(AppSize.touch));
      expect(tester.getSize(find.byType(FilledButton).first).height, greaterThanOrEqualTo(AppSize.button));
      expect(tester.getSize(find.byType(OutlinedButton).first).height, greaterThanOrEqualTo(AppSize.button));
    });

    testWidgets('로딩은 가격 행 모양 스켈레톤(원형 로딩 표시 없음)', (tester) async {
      final api = _SlowApi();
      await _pump(tester, _cand(), destination: _dest, api: api, settle: false);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const ValueKey('skeleton')), findsOneWidget);
      api.done.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('skeleton')), findsNothing);
    });

    testWidgets('상세를 못 불러오면 고정 문장과 다시 시도(예외 문구는 보이지 않는다)', (tester) async {
      await _pump(tester, _cand(), destination: _dest, api: _FailApi());
      expect(find.text('상세 정보를 불러오지 못했어요'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.text('다시 시도'), findsOneWidget);
    });

    for (final (w, h, s) in [(360.0, 740.0, 1.3), (320.0, 640.0, 1.3), (360.0, 740.0, 2.0)]) {
      testWidgets('글자 $s배 ${w.toInt()}x${h.toInt()}dp에서 overflow 없음', (tester) async {
        await _pump(tester, _cand(carwash: true, kpetro: true), destination: _dest, w: w, h: h, textScale: s);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
