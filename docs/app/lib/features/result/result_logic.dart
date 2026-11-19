import '../../core/models.dart';

/// 결과 화면의 정렬·필터·문구 로직. 서버를 다시 호출하지 않고 앱에서 처리한다(SPEC 6.2 끝, 8.1).

enum SortMode {
  netSaving('순이득순'),
  cheapest('최저가순'),
  minDetour('최소 우회순');

  const SortMode(this.label);
  final String label;
}

/// 필터 칩. 셀프 필터는 오피넷 상세에 셀프 여부가 없어 UI에서 숨긴다(SPEC 5.2, DECISIONS 2026-11-19).
enum CandidateFilter {
  carwash('세차'),
  kpetro('품질인증');

  const CandidateFilter(this.label);
  final String label;

  bool matches(Candidate c) => switch (this) {
        CandidateFilter.carwash => c.hasCarwash == true,
        CandidateFilter.kpetro => c.isKpetro == true,
      };
}

/// 서버 순위(순이득순)를 기준 순서로 삼는다. 동률은 서버 순위를 유지한다(안정 정렬).
List<Candidate> sortCandidates(List<Candidate> serverOrder, SortMode mode) {
  final indexed = [for (var i = 0; i < serverOrder.length; i++) (i, serverOrder[i])];
  switch (mode) {
    case SortMode.netSaving:
      break;
    case SortMode.cheapest:
      indexed.sort((a, b) {
        final c = a.$2.price.compareTo(b.$2.price);
        if (c != 0) return c;
        final d = a.$2.detourM.compareTo(b.$2.detourM);
        return d != 0 ? d : a.$1.compareTo(b.$1);
      });
    case SortMode.minDetour:
      indexed.sort((a, b) {
        final c = a.$2.detourM.compareTo(b.$2.detourM);
        if (c != 0) return c;
        final d = a.$2.price.compareTo(b.$2.price);
        return d != 0 ? d : a.$1.compareTo(b.$1);
      });
  }
  return [for (final e in indexed) e.$2];
}

List<Candidate> filterCandidates(List<Candidate> list, Set<CandidateFilter> active) =>
    active.isEmpty ? list : [for (final c in list) if (active.every((f) => f.matches(c))) c];

/// "최적 가성비" 배지 대상: 서버 순위 1위이고 순이득이 양수일 때만.
String? bestStationId(List<Candidate> serverOrder) {
  if (serverOrder.isEmpty) return null;
  final first = serverOrder.first;
  return (first.netSaving ?? 0) > 0 ? first.stationId : null;
}

/// 후보가 있는데 순이득이 모두 0 이하(값이 있는 경우만)면 true.
bool noMeaningfulGain(List<Candidate> list) =>
    list.isNotEmpty && list.every((c) => c.netSaving != null && c.netSaving! <= 0);

String formatWon(int n) {
  final s = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$buf원';
}

String formatDistance(int m) => m >= 1000 ? '${(m / 1000).toStringAsFixed(1)}km' : '${m}m';

/// "경로상 중간값 대비 약 N원 절약". 기준가가 없으면(후보 3개 미만) null.
String? savingText(Candidate c) {
  final n = c.netSaving;
  if (n == null) return null;
  if (n > 0) return '경로상 중간값 대비 약 ${formatWon(n)} 절약';
  if (n == 0) return '경로상 중간값과 비슷해요';
  return '경로상 중간값보다 약 ${formatWon(-n)} 더 들어요';
}

/// "원래 경로 대비 +350m · 약 1분" / 미검증은 "약 +350m 추정".
String detourText(Candidate c) {
  final d = '+${formatDistance(c.detourM)}';
  if (!c.detourVerified) return '약 $d 추정';
  final s = c.detourS;
  if (s == null) return '원래 경로 대비 $d';
  final min = (s / 60).round();
  return '원래 경로 대비 $d · ${min < 1 ? '1분 미만' : '약 $min분'}';
}

/// 가격 갱신 시각의 상대 표기.
String updatedText(DateTime updatedAt, DateTime now) {
  final diff = now.difference(updatedAt);
  if (diff.inMinutes < 1) return '방금 갱신';
  if (diff.inMinutes < 60) return '${diff.inMinutes}분 전 갱신';
  if (diff.inHours < 24) return '${diff.inHours}시간 전 갱신';
  return '${diff.inDays}일 전 갱신';
}

String naviButtonLabel(Navi navi, {required bool viaStation}) =>
    viaStation && navi.supportsVia ? '${navi.withRo} 경유지 안내' : '${navi.withRo} 주유소만 안내';

String degradedBanner(String? degraded) => switch (degraded) {
      'no_route' => '경로를 불러오지 못해 출발지–목적지 직선 기준으로 추정했어요. 우회 거리는 실제와 다를 수 있어요',
      'estimated_detour' => '일부 우회 거리를 실측하지 못해 추정값으로 보여드려요',
      _ => '',
    };

/// 상태가 바뀌었을 때 문장에 넣는 거리·시간 요약.
String routeSummary(RouteInfo r) {
  final min = (r.durationS / 60).round();
  final dur = min >= 60 ? '${min ~/ 60}시간 ${min % 60}분' : '$min분';
  return '${formatDistance(r.distanceM)} · $dur';
}
