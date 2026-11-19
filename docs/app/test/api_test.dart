import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oilpick/core/api.dart';
import 'package:oilpick/core/models.dart';

/// 요청을 기록하고 준비된 응답을 돌려주는 어댑터.
class StubAdapter implements HttpClientAdapter {
  StubAdapter(this.status, this.body);
  final int status;
  final Object body;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    last = options;
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

DioApi apiWith(StubAdapter a) {
  final dio = Dio(BaseOptions(baseUrl: 'http://x', headers: {'X-Install-Id': 'abc'}))..httpClientAdapter = a;
  return DioApi(installId: 'abc', dio: dio);
}

const emptySearch = {
  'route': null,
  'baseline_price': null,
  'degraded': 'no_route',
  'candidates': [],
  'source_notice': 'n',
};

void main() {
  test('route-search 요청 본문: 리터 모드는 liters만, kmpl 생략', () async {
    final a = StubAdapter(200, emptySearch);
    await apiWith(a).routeSearch(
      origin: const LatLng(37.5, 127.0),
      destination: const LatLng(37.4, 127.1),
      fuel: Fuel.diesel,
      liters: 40,
      priority: 'distance',
    );
    expect(a.last!.method, 'POST');
    expect(a.last!.path, '/v1/route-search');
    expect(a.last!.headers['X-Install-Id'], 'abc');
    expect(a.last!.data, {
      'origin': {'lat': 37.5, 'lng': 127.0},
      'destination': {'lat': 37.4, 'lng': 127.1},
      'fuel': 'diesel',
      'liters': 40.0,
      'priority': 'distance',
    });
  });

  test('route-search 요청 본문: 금액 모드는 amount_krw만', () async {
    final a = StubAdapter(200, emptySearch);
    await apiWith(a).routeSearch(
      origin: const LatLng(1, 2),
      destination: const LatLng(3, 4),
      fuel: Fuel.gasoline,
      amountKrw: 50000,
      kmpl: 10,
    );
    final d = a.last!.data as Map;
    expect(d.containsKey('liters'), isFalse);
    expect(d['amount_krw'], 50000);
    expect(d['kmpl'], 10);
  });

  test('nearby 쿼리와 places 쿼리', () async {
    final a = StubAdapter(200, emptySearch);
    await apiWith(a).nearby(at: const LatLng(37.5, 127.0), radiusM: 3000, fuel: Fuel.gasoline, liters: 40);
    expect(a.last!.path, '/v1/nearby');
    expect(a.last!.queryParameters, {'lat': 37.5, 'lng': 127.0, 'radius_m': 3000, 'fuel': 'gasoline', 'liters': 40.0});

    final p = StubAdapter(200, [
      {'name': '강남역', 'address': '서울', 'lat': 37.498, 'lng': 127.027},
    ]);
    final places = await apiWith(p).places('강남', near: const LatLng(37.5, 127.0));
    expect(p.last!.queryParameters, {'q': '강남', 'lat': 37.5, 'lng': 127.0});
    expect(places.single.name, '강남역');
  });

  test('주유소 상세 응답 파싱', () async {
    final a = StubAdapter(200, {
      'station_id': 'A1',
      'name': 'OO',
      'brand': 'SKE',
      'address': null,
      'lat': 37.5,
      'lng': 127.0,
      'is_self': null,
      'has_carwash': true,
      'is_kpetro': null,
      'prices': [
        {'fuel': 'gasoline', 'price': 1615, 'updated_at': '2026-11-19T06:31:00+09:00'},
      ],
      'source_notice': 'n',
    });
    final d = await apiWith(a).station('A1');
    expect(a.last!.path, '/v1/stations/A1');
    expect(d.address, isNull);
    expect(d.prices.single.price, 1615);
  });

  test('서버 오류 {code, message}는 ApiException으로', () async {
    final a = StubAdapter(400, {'code': 'invalid_request', 'message': '잘못된 요청: body.liters'});
    expect(
      apiWith(a).nearby(at: const LatLng(1, 2), radiusM: 3000, fuel: Fuel.gasoline),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'invalid_request').having((e) => e.message, 'message', contains('잘못된 요청'))),
    );
  });
}
