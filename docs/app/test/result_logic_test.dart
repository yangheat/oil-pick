import 'package:flutter_test/flutter_test.dart';
import 'package:oilpick/core/models.dart';
import 'package:oilpick/features/result/result_logic.dart';

import 'helpers.dart';

void main() {
  final list = FakeApi.defaultCandidates(); // A(1615,700m) B(1590,1500m) C(1640,100m) D(1700,50m)

  List<String> ids(List<Candidate> l) => [for (final c in l) c.stationId];

  group('정렬', () {
    test('순이득순은 서버 순서를 유지한다', () {
      expect(ids(sortCandidates(list, SortMode.netSaving)), ['A', 'B', 'C', 'D']);
    });

    test('최저가순: 가격 오름차순', () {
      expect(ids(sortCandidates(list, SortMode.cheapest)), ['B', 'A', 'C', 'D']);
    });

    test('최저가 동률이면 우회 거리 오름차순', () {
      final l = [cand('X', price: 1600, detourM: 500), cand('Y', price: 1600, detourM: 100)];
      expect(ids(sortCandidates(l, SortMode.cheapest)), ['Y', 'X']);
    });

    test('최소 우회순: 우회 거리 오름차순', () {
      expect(ids(sortCandidates(list, SortMode.minDetour)), ['D', 'C', 'A', 'B']);
    });

    test('완전 동률이면 서버 순위를 유지한다', () {
      final l = [cand('X', price: 1600, detourM: 100), cand('Y', price: 1600, detourM: 100)];
      expect(ids(sortCandidates(l, SortMode.minDetour)), ['X', 'Y']);
    });

    test('원본 목록을 바꾸지 않는다', () {
      sortCandidates(list, SortMode.cheapest);
      expect(ids(list), ['A', 'B', 'C', 'D']);
    });
  });

  group('필터', () {
    test('필터 없음은 그대로', () {
      expect(filterCandidates(list, {}).length, 4);
    });

    test('세차: hasCarwash가 true인 곳만(null은 모름이라 제외)', () {
      expect(ids(filterCandidates(list, {CandidateFilter.carwash})), ['A', 'C']);
    });

    test('품질인증', () {
      expect(ids(filterCandidates(list, {CandidateFilter.kpetro})), ['C']);
    });

    test('여러 필터는 모두 만족해야 한다', () {
      expect(ids(filterCandidates(list, {CandidateFilter.carwash, CandidateFilter.kpetro})), ['C']);
    });
  });

  group('배지·메시지', () {
    test('최적 가성비 배지는 서버 1위가 순이득 양수일 때만', () {
      expect(bestStationId(list), 'A');
      expect(bestStationId([cand('Z', net: 0)]), isNull);
      expect(bestStationId([cand('Z', net: null)]), isNull);
      expect(bestStationId([]), isNull);
    });

    test('순이득이 모두 0 이하면 가격 차이 안내', () {
      expect(noMeaningfulGain([cand('a', net: 0), cand('b', net: -30)]), isTrue);
      expect(noMeaningfulGain([cand('a', net: 0), cand('b', net: 5)]), isFalse);
      expect(noMeaningfulGain([cand('a', net: null)]), isFalse); // 기준가 없음 = 판단 불가
      expect(noMeaningfulGain([]), isFalse);
    });
  });

  group('문구', () {
    test('절약 문구', () {
      expect(savingText(cand('a', net: 2506)), '경로상 중간값 대비 약 2,506원 절약');
      expect(savingText(cand('a', net: 0)), '경로상 중간값과 비슷해요');
      expect(savingText(cand('a', net: -120)), '경로상 중간값보다 약 120원 더 들어요');
      expect(savingText(cand('a', net: null)), isNull);
    });

    test('우회 문구: 검증됨', () {
      expect(detourText(cand('a', detourM: 350, detourS: 60)), '원래 경로 대비 +350m · 약 1분');
      expect(detourText(cand('a', detourM: 1200, detourS: 150)), '원래 경로 대비 +1.2km · 약 3분');
      expect(detourText(cand('a', detourM: 20, detourS: 10)), '원래 경로 대비 +20m · 1분 미만');
    });

    test('우회 문구: 미검증은 추정 표기', () {
      expect(detourText(cand('a', detourM: 350, detourS: null, verified: false)), '약 +350m 추정');
    });

    test('갱신 시각', () {
      final now = DateTime(2026, 11, 20, 12, 0);
      expect(updatedText(DateTime(2026, 11, 20, 11, 59, 40), now), '방금 갱신');
      expect(updatedText(DateTime(2026, 11, 20, 11, 15), now), '45분 전 갱신');
      expect(updatedText(DateTime(2026, 11, 20, 6, 30), now), '5시간 전 갱신');
      expect(updatedText(DateTime(2026, 11, 18, 12, 0), now), '2일 전 갱신');
    });

    test('금액·거리 형식', () {
      expect(formatWon(0), '0원');
      expect(formatWon(999), '999원');
      expect(formatWon(1615), '1,615원');
      expect(formatWon(1234567), '1,234,567원');
      expect(formatDistance(999), '999m');
      expect(formatDistance(1000), '1.0km');
    });

    test('내비 버튼 문구: TMAP은 경유지를 못 넘겨 주유소만 안내', () {
      expect(naviButtonLabel(Navi.kakao, viaStation: true), '카카오내비로 경유지 안내');
      expect(naviButtonLabel(Navi.naver, viaStation: true), '네이버지도로 경유지 안내');
      expect(naviButtonLabel(Navi.tmap, viaStation: true), 'TMAP으로 주유소만 안내');
      expect(naviButtonLabel(Navi.kakao, viaStation: false), '카카오내비로 주유소만 안내');
    });

    test('degraded 배너 문구', () {
      expect(degradedBanner('no_route'), contains('직선'));
      expect(degradedBanner('estimated_detour'), contains('추정'));
      expect(degradedBanner(null), isEmpty);
    });
  });

  group('모델 파싱', () {
    test('SPEC 7 응답 예시', () {
      final r = SearchResult.fromJson({
        'route': {'distance_m': 31250, 'duration_s': 2710},
        'baseline_price': 1680,
        'degraded': null,
        'candidates': [
          {
            'station_id': 'A0001234',
            'name': 'OO주유소',
            'brand': 'SKE',
            'lat': 37.41,
            'lng': 127.03,
            'price': 1615,
            'price_updated_at': '2026-11-19T06:31:00+09:00',
            'detour_m': 350,
            'detour_s': 60,
            'detour_verified': true,
            'gross_saving': 2600,
            'net_saving': 2553,
            'is_self': null,
            'has_carwash': true,
            'is_kpetro': false,
          }
        ],
        'source_notice': '유가정보 출처: 한국석유공사 오피넷',
      });
      expect(r.route!.distanceM, 31250);
      expect(r.candidates.single.netSaving, 2553);
      expect(r.candidates.single.isSelf, isNull);
      expect(r.degraded, isNull);
    });

    test('no_route 폴백은 route가 null', () {
      final r = SearchResult.fromJson({
        'route': null,
        'baseline_price': null,
        'degraded': 'no_route',
        'candidates': [],
        'source_notice': '',
      });
      expect(r.route, isNull);
      expect(r.degraded, 'no_route');
    });
  });

  group('설정', () {
    test('주유량은 리터·금액 중 하나만 서버로 보낸다', () {
      const byLiters = UserSettings(amountMode: AmountMode.liters, liters: 30);
      expect(byLiters.litersParam, 30);
      expect(byLiters.amountParam, isNull);
      const byKrw = UserSettings(amountMode: AmountMode.krw, amountKrw: 50000);
      expect(byKrw.litersParam, isNull);
      expect(byKrw.amountParam, 50000);
    });
  });
}
