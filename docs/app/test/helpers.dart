import 'package:oilpick/core/api.dart';
import 'package:oilpick/core/location.dart';
import 'package:oilpick/core/models.dart';

Candidate cand(
  String id, {
  String name = '주유소',
  int price = 1650,
  int detourM = 300,
  int? detourS = 60,
  bool verified = true,
  int? net = 1000,
  int? gross,
  bool? carwash,
  bool? kpetro,
  DateTime? updated,
}) =>
    Candidate(
      stationId: id,
      name: name,
      brand: 'SKE',
      lat: 37.5,
      lng: 127.0,
      price: price,
      priceUpdatedAt: updated ?? DateTime(2026, 11, 20, 6, 30),
      detourM: detourM,
      detourS: detourS,
      detourVerified: verified,
      grossSaving: gross,
      netSaving: net,
      isSelf: null,
      hasCarwash: carwash,
      isKpetro: kpetro,
    );

SearchResult result(List<Candidate> list, {String? degraded, int? baseline = 1680, RouteInfo? route}) => SearchResult(
      route: route ?? const RouteInfo(distanceM: 10700, durationS: 1500),
      baselinePrice: baseline,
      degraded: degraded,
      candidates: list,
      sourceNotice: '유가정보 출처: 한국석유공사 오피넷',
    );

/// 호출 횟수를 세는 가짜 API.
class FakeApi implements OilPickApi {
  FakeApi({List<Candidate>? candidates}) : candidates = candidates ?? defaultCandidates();

  List<Candidate> candidates;
  int routeCalls = 0;
  int nearbyCalls = 0;
  int placeCalls = 0;
  final routePriorities = <String>[];
  Object? routeError;
  String? degraded;

  static List<Candidate> defaultCandidates() => [
        cand('A', name: 'A주유소', price: 1615, detourM: 700, net: 2506, carwash: true),
        cand('B', name: 'B주유소', price: 1590, detourM: 1500, net: 2000, carwash: false),
        cand('C', name: 'C주유소', price: 1640, detourM: 100, net: 1500, carwash: true, kpetro: true),
        cand('D', name: 'D주유소', price: 1700, detourM: 50, net: 100, verified: false, detourS: null),
      ];

  @override
  Future<SearchResult> routeSearch({
    required LatLng origin,
    required LatLng destination,
    required Fuel fuel,
    double? liters,
    int? amountKrw,
    double? kmpl,
    String priority = 'recommend',
  }) async {
    routeCalls++;
    routePriorities.add(priority);
    if (routeError != null) throw routeError!;
    return result(candidates, degraded: degraded);
  }

  @override
  Future<SearchResult> nearby({
    required LatLng at,
    required int radiusM,
    required Fuel fuel,
    double? liters,
    int? amountKrw,
    double? kmpl,
  }) async {
    nearbyCalls++;
    return result(candidates, route: null);
  }

  @override
  Future<StationDetail> station(String id) async => StationDetail(
        stationId: id,
        name: '$id주유소',
        brand: 'SKE',
        address: '서울 강남구 테헤란로 1',
        lat: 37.5,
        lng: 127.0,
        prices: [
          FuelPrice(fuel: 'gasoline', price: 1615, updatedAt: DateTime(2026, 11, 20, 6, 30)),
          FuelPrice(fuel: 'diesel', price: 1500, updatedAt: DateTime(2026, 11, 20, 6, 30)),
        ],
        sourceNotice: '유가정보 출처: 한국석유공사 오피넷',
      );

  @override
  Future<List<Place>> places(String query, {LatLng? near}) async {
    placeCalls++;
    return [
      const Place(name: '강남역', address: '서울 강남구 강남대로 396', lat: 37.498, lng: 127.027),
      const Place(name: '강남구청', address: '서울 강남구 학동로 426', lat: 37.517, lng: 127.047),
    ];
  }
}

class FakeLocation implements LocationService {
  FakeLocation([this.state = const LocationState(LocationStatus.granted, LatLng(37.5665, 126.978))]);
  LocationState state;
  int requests = 0;

  @override
  Future<LocationState> current() async => state;

  @override
  Future<LocationState> request() async {
    requests++;
    return state;
  }

  @override
  Future<void> openSettings() async {}
}
