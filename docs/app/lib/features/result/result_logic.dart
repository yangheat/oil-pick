import 'dart:math' as math;

import '../../core/models.dart';

/// 결과 화면의 정렬·필터·문구 로직. 서버를 다시 호출하지 않고 앱에서 처리한다(SPEC 6.2 끝, 8.1).

enum SortMode {
  netSaving('추천순'),
  cheapest('최저가순'),
  minDetour('최소 우회순');

  const SortMode(this.label);
  final String label;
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

/// "최적 가성비" 배지 대상: 서버 순위 1위이고 순이득이 양수일 때만.
String? bestStationId(List<Candidate> serverOrder) {
  if (serverOrder.isEmpty) return null;
  final first = serverOrder.first;
  return (first.netSaving ?? 0) > 0 ? first.stationId : null;
}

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

/// "우회 +350m · 1분" / 미검증은 "우회 약 +350m".
String detourText(Candidate c) {
  final d = '+${formatDistance(c.detourM)}';
  if (!c.detourVerified) return '우회 약 $d';
  final s = c.detourS;
  if (s == null) return '우회 $d';
  final min = (s / 60).round();
  return '우회 $d · ${min < 1 ? '1분 미만' : '$min분'}';
}

/// 두 지점의 직선거리(m, 하버사인). 홈 주변 목록에서 "현위치에서" 거리를 보여 줄 때 쓴다.
int straightDistanceM(LatLng a, LatLng b) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLng = rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return (2 * r * math.asin(math.sqrt(h))).round();
}

/// 홈 주변 목록의 거리 문구: 목적지가 없어 "우회"가 뜻이 통하지 않으므로 현위치에서의 직선거리 "현위치에서 약 2.3km".
String distanceFromText(LatLng from, Candidate c) =>
    '현위치에서 약 ${formatDistance(straightDistanceM(from, LatLng(c.lat, c.lng)))}';

/// 오피넷 상표 코드(`POLL_DIV_CD`) → 한글 이름. 오피넷 공식 API 안내의 코드표만 넣는다
/// (DECISIONS 2026-11-21 D3 상세 시트). 표에 없는 코드는 표시하지 않는다.
const _brandNames = {
  'SKE': 'SK에너지',
  'GSC': 'GS칼텍스',
  'HDO': '현대오일뱅크',
  'SOL': 'S-OIL',
  'RTE': '자영알뜰',
  'RTX': '고속도로알뜰',
  'NHO': '농협알뜰',
  'ETC': '자가상표',
  'E1G': 'E1',
  'SKG': 'SK가스',
};

/// 상표 코드의 한글 이름. 표에 없거나 비어 있으면 null(화면에 쓰지 않는다, DESIGN 7.3).
String? brandName(String code) => _brandNames[code];

/// "SK에너지 · 3시간 전 갱신"처럼 브랜드 이름(있을 때만)과 갱신 시각을 잇는다.
String brandUpdatedText(Candidate c, DateTime now) {
  final b = brandName(c.brand);
  final u = updatedText(c.priceUpdatedAt, now);
  return b == null ? u : '$b · $u';
}

/// 상세 시트의 부가 정보: 세차·품질인증이 true인 것만 "세차 · 품질인증". 없으면 null(DESIGN 7.3).
String? extrasText(Candidate c) {
  final parts = [if (c.hasCarwash == true) '세차', if (c.isKpetro == true) '품질인증'];
  return parts.isEmpty ? null : parts.join(' · ');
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
