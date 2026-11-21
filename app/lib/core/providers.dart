import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../navi/navi_service.dart';
import 'api.dart';
import 'config.dart';
import 'location.dart';
import 'models.dart';
import 'storage.dart';

/// main()에서 SharedPreferences를 읽은 뒤 override한다.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final storeProvider = Provider<AppStore>((ref) => AppStore(ref.watch(sharedPreferencesProvider)));

final apiProvider = Provider<OilPickApi>((ref) => DioApi(installId: ref.watch(storeProvider).installId()));

final naviServiceProvider = Provider<NaviService>((ref) => NaviService(kakaoReady: kakaoNativeAppKey.isNotEmpty));

final locationServiceProvider = Provider<LocationService>((ref) => GeolocatorLocationService());

/// 현재 위치. 권한을 요청한 뒤에는 `ref.invalidate`로 다시 읽는다.
final locationProvider = FutureProvider<LocationState>((ref) => ref.watch(locationServiceProvider).current());

class SettingsNotifier extends Notifier<UserSettings> {
  @override
  UserSettings build() => ref.watch(storeProvider).loadSettings();

  Future<void> update(UserSettings Function(UserSettings) change) async {
    state = change(state);
    await ref.read(storeProvider).saveSettings(state);
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, UserSettings>(SettingsNotifier.new);

class Favorites {
  const Favorites({this.home, this.work, this.recents = const []});
  final Place? home;
  final Place? work;
  final List<Place> recents;
}

class FavoritesNotifier extends Notifier<Favorites> {
  @override
  Favorites build() {
    final s = ref.watch(storeProvider);
    return Favorites(home: s.home, work: s.work, recents: s.recents);
  }

  Future<void> setHome(Place? p) async {
    await ref.read(storeProvider).setHome(p);
    state = Favorites(home: p, work: state.work, recents: state.recents);
  }

  Future<void> setWork(Place? p) async {
    await ref.read(storeProvider).setWork(p);
    state = Favorites(home: state.home, work: p, recents: state.recents);
  }

  Future<void> addRecent(Place p) async {
    final next = await ref.read(storeProvider).addRecent(p);
    state = Favorites(home: state.home, work: state.work, recents: next);
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, Favorites>(FavoritesNotifier.new);

/// 홈 주변 모드: 반경 3km(SPEC 8.1). 위치·설정이 바뀌면 다시 조회한다.
const homeNearbyRadiusM = 3000;

final nearbyProvider = FutureProvider.autoDispose<SearchResult?>((ref) async {
  final loc = await ref.watch(locationProvider.future);
  if (!loc.ok) return null;
  final s = ref.watch(settingsProvider);
  return ref.watch(apiProvider).nearby(
        at: loc.position!,
        radiusM: homeNearbyRadiusM,
        fuel: s.fuel,
        liters: s.litersParam,
        amountKrw: s.amountParam,
        kmpl: s.kmpl,
      );
});

/// 경로 검색 키. 같은 화면 방문 안에서 탭을 오가도 다시 호출하지 않도록 방문마다 nonce를 둔다.
typedef SearchKey = ({
  double oLat,
  double oLng,
  double dLat,
  double dLng,
  String priority,
  String fuel,
  double? liters,
  int? amountKrw,
  double? kmpl,
  int nonce,
});

final routeSearchProvider = FutureProvider.family<SearchResult, SearchKey>((ref, k) {
  return ref.watch(apiProvider).routeSearch(
        origin: LatLng(k.oLat, k.oLng),
        destination: LatLng(k.dLat, k.dLng),
        fuel: Fuel.fromApi(k.fuel),
        liters: k.liters,
        amountKrw: k.amountKrw,
        kmpl: k.kmpl,
        priority: k.priority,
      );
});

final stationDetailProvider = FutureProvider.autoDispose.family<StationDetail, String>(
  (ref, id) => ref.watch(apiProvider).station(id),
);
