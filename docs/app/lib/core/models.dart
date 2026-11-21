import 'config.dart';

/// 서버 응답·설정 모델 (SPEC 7, 8.1). 좌표는 WGS84.
class LatLng {
  const LatLng(this.lat, this.lng);
  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) => other is LatLng && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

enum Fuel {
  gasoline('gasoline', '휘발유'),
  diesel('diesel', '경유'),
  premium('premium', '고급휘발유');

  const Fuel(this.api, this.label);
  final String api;
  final String label;

  static Fuel fromApi(String? v) => Fuel.values.firstWhere((f) => f.api == v, orElse: () => Fuel.gasoline);
}

/// 서버가 돌려주는 유종 이름의 표시용 라벨(LPG 포함).
String fuelLabel(String api) => switch (api) {
      'gasoline' => '휘발유',
      'diesel' => '경유',
      'premium' => '고급휘발유',
      'lpg' => 'LPG',
      _ => api,
    };

enum Navi {
  kakao('kakao', '카카오내비', true),
  tmap('tmap', 'TMAP', false),
  naver('naver', '네이버지도', true);

  const Navi(this.id, this.label, this._supportsVia);
  final String id;
  final String label;

  final bool _supportsVia;

  /// 경유지 전달 가능 여부. TMAP은 확인된 방법이 없어 "주유소만 안내"로 동작한다. 실험 스위치
  /// (`TMAP_VIA=true`)를 켜면 경유 URL을 시험한다(SPEC 8.2, DECISIONS 2026-11-21).
  bool get supportsVia => this == Navi.tmap ? tmapViaExperiment : _supportsVia;

  /// "~로" 조사가 붙은 이름(TMAP은 받침 발음이라 "으로").
  String get withRo => this == Navi.tmap ? '$label으로' : '$label로';

  /// "~가" 조사가 붙은 이름(TMAP은 "티맵"이라 "이").
  String get withGa => this == Navi.tmap ? '$label이' : '$label가';

  static Navi fromId(String? v) => Navi.values.firstWhere((n) => n.id == v, orElse: () => Navi.kakao);
}

class Place {
  const Place({required this.name, required this.address, required this.lat, required this.lng});
  final String name;
  final String address;
  final double lat;
  final double lng;

  LatLng get latLng => LatLng(lat, lng);

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        name: j['name'] as String,
        address: (j['address'] as String?) ?? '',
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'name': name, 'address': address, 'lat': lat, 'lng': lng};

  bool sameAs(Place o) => (lat - o.lat).abs() < 1e-6 && (lng - o.lng).abs() < 1e-6;
}

class Candidate {
  const Candidate({
    required this.stationId,
    required this.name,
    required this.brand,
    required this.lat,
    required this.lng,
    required this.price,
    required this.priceUpdatedAt,
    required this.detourM,
    required this.detourS,
    required this.detourVerified,
    required this.grossSaving,
    required this.netSaving,
    required this.isSelf,
    required this.hasCarwash,
    required this.isKpetro,
  });

  final String stationId;
  final String name;
  final String brand;
  final double lat;
  final double lng;
  final int price;
  final DateTime priceUpdatedAt;
  final int detourM;
  final int? detourS;
  final bool detourVerified;
  final int? grossSaving;
  final int? netSaving;
  final bool? isSelf;
  final bool? hasCarwash;
  final bool? isKpetro;

  Place get asPlace => Place(name: name, address: '', lat: lat, lng: lng);

  factory Candidate.fromJson(Map<String, dynamic> j) => Candidate(
        stationId: j['station_id'] as String,
        name: j['name'] as String,
        brand: (j['brand'] as String?) ?? '',
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        price: (j['price'] as num).toInt(),
        priceUpdatedAt: DateTime.parse(j['price_updated_at'] as String),
        detourM: (j['detour_m'] as num).toInt(),
        detourS: (j['detour_s'] as num?)?.toInt(),
        detourVerified: j['detour_verified'] as bool,
        grossSaving: (j['gross_saving'] as num?)?.toInt(),
        netSaving: (j['net_saving'] as num?)?.toInt(),
        isSelf: j['is_self'] as bool?,
        hasCarwash: j['has_carwash'] as bool?,
        isKpetro: j['is_kpetro'] as bool?,
      );
}

class RouteInfo {
  const RouteInfo({required this.distanceM, required this.durationS});
  final int distanceM;
  final int durationS;
}

class SearchResult {
  const SearchResult({
    required this.route,
    required this.baselinePrice,
    required this.degraded,
    required this.candidates,
    required this.sourceNotice,
  });

  final RouteInfo? route;
  final int? baselinePrice;

  /// `no_route` | `estimated_detour` | null
  final String? degraded;
  final List<Candidate> candidates;
  final String sourceNotice;

  factory SearchResult.fromJson(Map<String, dynamic> j) {
    final r = j['route'] as Map<String, dynamic>?;
    return SearchResult(
      route: r == null
          ? null
          : RouteInfo(distanceM: (r['distance_m'] as num).toInt(), durationS: (r['duration_s'] as num).toInt()),
      baselinePrice: (j['baseline_price'] as num?)?.toInt(),
      degraded: j['degraded'] as String?,
      candidates: [for (final c in (j['candidates'] as List)) Candidate.fromJson(c as Map<String, dynamic>)],
      sourceNotice: (j['source_notice'] as String?) ?? '',
    );
  }
}

class FuelPrice {
  const FuelPrice({required this.fuel, required this.price, required this.updatedAt});
  final String fuel;
  final int price;
  final DateTime updatedAt;
}

class StationDetail {
  const StationDetail({
    required this.stationId,
    required this.name,
    required this.brand,
    required this.address,
    required this.lat,
    required this.lng,
    required this.prices,
    required this.sourceNotice,
  });

  final String stationId;
  final String name;
  final String brand;
  final String? address;
  final double lat;
  final double lng;
  final List<FuelPrice> prices;
  final String sourceNotice;

  factory StationDetail.fromJson(Map<String, dynamic> j) => StationDetail(
        stationId: j['station_id'] as String,
        name: j['name'] as String,
        brand: (j['brand'] as String?) ?? '',
        address: j['address'] as String?,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        prices: [
          for (final p in (j['prices'] as List))
            FuelPrice(
              fuel: p['fuel'] as String,
              price: (p['price'] as num).toInt(),
              updatedAt: DateTime.parse(p['updated_at'] as String),
            ),
        ],
        sourceNotice: (j['source_notice'] as String?) ?? '',
      );
}

/// 주유량 입력 방식. 리터 또는 금액(SPEC 8.1 온보딩, 6.3).
enum AmountMode { liters, krw }

/// 사용자 설정(기기에만 저장).
class UserSettings {
  const UserSettings({
    this.onboardingDone = false,
    this.navi = Navi.kakao,
    this.fuel = Fuel.gasoline,
    this.amountMode = AmountMode.liters,
    this.liters = 40,
    this.amountKrw = 60000,
    this.kmpl,
  });

  final bool onboardingDone;
  final Navi navi;
  final Fuel fuel;
  final AmountMode amountMode;
  final double liters;
  final int amountKrw;

  /// null = 건너뜀(서버 기본값 사용)
  final double? kmpl;

  /// 서버로 보낼 주유량. 모드에 따라 liters 또는 amount_krw 중 하나만 채운다.
  double? get litersParam => amountMode == AmountMode.liters ? liters : null;
  int? get amountParam => amountMode == AmountMode.krw ? amountKrw : null;

  UserSettings copyWith({
    bool? onboardingDone,
    Navi? navi,
    Fuel? fuel,
    AmountMode? amountMode,
    double? liters,
    int? amountKrw,
    double? kmpl,
    bool clearKmpl = false,
  }) =>
      UserSettings(
        onboardingDone: onboardingDone ?? this.onboardingDone,
        navi: navi ?? this.navi,
        fuel: fuel ?? this.fuel,
        amountMode: amountMode ?? this.amountMode,
        liters: liters ?? this.liters,
        amountKrw: amountKrw ?? this.amountKrw,
        kmpl: clearKmpl ? null : (kmpl ?? this.kmpl),
      );
}
