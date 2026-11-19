import 'package:geolocator/geolocator.dart';

import 'models.dart';

enum LocationStatus { granted, denied, deniedForever, serviceOff, error }

class LocationState {
  const LocationState(this.status, [this.position]);
  final LocationStatus status;
  final LatLng? position;

  bool get ok => status == LocationStatus.granted && position != null;
}

/// 위치 조회(앱 사용 중 권한만). 화면은 인터페이스에만 의존한다(테스트에서 대체).
abstract class LocationService {
  /// 권한 요청 없이 현재 상태와 위치를 읽는다.
  Future<LocationState> current();

  /// 권한을 요청하고 위치를 읽는다.
  Future<LocationState> request();

  /// 시스템 설정 화면 열기(영구 거부 시).
  Future<void> openSettings();
}

class GeolocatorLocationService implements LocationService {
  Future<LocationState> _read() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 10)),
      );
      return LocationState(LocationStatus.granted, LatLng(p.latitude, p.longitude));
    } catch (_) {
      // 새 위치를 못 받으면(절전·약한 신호) 마지막으로 알려진 위치를 쓴다.
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return LocationState(LocationStatus.granted, LatLng(last.latitude, last.longitude));
      } catch (_) {}
      return const LocationState(LocationStatus.error);
    }
  }

  LocationState? _blocked(LocationPermission perm) {
    if (perm == LocationPermission.deniedForever) return const LocationState(LocationStatus.deniedForever);
    if (perm == LocationPermission.denied || perm == LocationPermission.unableToDetermine) {
      return const LocationState(LocationStatus.denied);
    }
    return null;
  }

  @override
  Future<LocationState> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationState(LocationStatus.serviceOff);
      final blocked = _blocked(await Geolocator.checkPermission());
      return blocked ?? await _read();
    } catch (_) {
      return const LocationState(LocationStatus.error);
    }
  }

  @override
  Future<LocationState> request() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationState(LocationStatus.serviceOff);
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      final blocked = _blocked(perm);
      return blocked ?? await _read();
    } catch (_) {
      return const LocationState(LocationStatus.error);
    }
  }

  @override
  Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }
}
