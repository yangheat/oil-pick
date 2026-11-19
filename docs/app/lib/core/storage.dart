import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// 기기 저장소. 설정·즐겨찾기·최근 검색은 서버로 보내지 않는다(SPEC 4, 8.1).
class AppStore {
  AppStore(this._p);
  final SharedPreferences _p;

  static const maxRecents = 5;

  String installId() {
    final saved = _p.getString('install_id');
    if (saved != null && saved.isNotEmpty) return saved;
    final rnd = Random.secure();
    final id = List.generate(32, (_) => rnd.nextInt(16).toRadixString(16)).join();
    _p.setString('install_id', id);
    return id;
  }

  UserSettings loadSettings() {
    const d = UserSettings();
    return UserSettings(
      onboardingDone: _p.getBool('onboarding_done') ?? false,
      navi: Navi.fromId(_p.getString('navi')),
      fuel: Fuel.fromApi(_p.getString('fuel')),
      amountMode: _p.getString('amount_mode') == 'krw' ? AmountMode.krw : AmountMode.liters,
      liters: _p.getDouble('liters') ?? d.liters,
      amountKrw: _p.getInt('amount_krw') ?? d.amountKrw,
      kmpl: _p.getDouble('kmpl'),
    );
  }

  Future<void> saveSettings(UserSettings s) async {
    await _p.setBool('onboarding_done', s.onboardingDone);
    await _p.setString('navi', s.navi.id);
    await _p.setString('fuel', s.fuel.api);
    await _p.setString('amount_mode', s.amountMode == AmountMode.krw ? 'krw' : 'liters');
    await _p.setDouble('liters', s.liters);
    await _p.setInt('amount_krw', s.amountKrw);
    if (s.kmpl == null) {
      await _p.remove('kmpl');
    } else {
      await _p.setDouble('kmpl', s.kmpl!);
    }
  }

  Place? _place(String key) {
    final raw = _p.getString(key);
    if (raw == null) return null;
    try {
      return Place.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Place? get home => _place('fav_home');
  Place? get work => _place('fav_work');

  Future<void> setHome(Place? p) => _setPlace('fav_home', p);
  Future<void> setWork(Place? p) => _setPlace('fav_work', p);

  Future<void> _setPlace(String key, Place? p) async {
    if (p == null) {
      await _p.remove(key);
    } else {
      await _p.setString(key, jsonEncode(p.toJson()));
    }
  }

  List<Place> get recents {
    final raw = _p.getString('recents');
    if (raw == null) return const [];
    try {
      return [for (final j in (jsonDecode(raw) as List)) Place.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return const [];
    }
  }

  /// 최근 목적지 맨 앞에 추가. 같은 좌표는 합치고 5개까지만 둔다.
  Future<List<Place>> addRecent(Place p) async {
    final next = [p, ...recents.where((r) => !r.sameAs(p))].take(maxRecents).toList();
    await _p.setString('recents', jsonEncode([for (final r in next) r.toJson()]));
    return next;
  }
}
