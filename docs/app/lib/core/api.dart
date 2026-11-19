import 'package:dio/dio.dart';

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.code, this.status});
  final String message;
  final String? code;
  final int? status;

  @override
  String toString() => message;
}

/// 백엔드 API (SPEC 7). 화면은 이 인터페이스에만 의존한다(테스트에서 대체).
abstract class OilPickApi {
  Future<SearchResult> routeSearch({
    required LatLng origin,
    required LatLng destination,
    required Fuel fuel,
    double? liters,
    int? amountKrw,
    double? kmpl,
    String priority = 'recommend',
  });

  Future<SearchResult> nearby({
    required LatLng at,
    required int radiusM,
    required Fuel fuel,
    double? liters,
    int? amountKrw,
    double? kmpl,
  });

  Future<StationDetail> station(String id);

  Future<List<Place>> places(String query, {LatLng? near});
}

class DioApi implements OilPickApi {
  DioApi({required String installId, Dio? dio, String baseUrl = apiBaseUrl})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 20),
              headers: {'X-Install-Id': installId},
            ));

  final Dio _dio;

  Future<T> _call<T>(Future<Response<dynamic>> Function() req, T Function(dynamic) parse) async {
    try {
      final res = await req();
      return parse(res.data);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['message'] is String) {
        throw ApiException(data['message'] as String, code: data['code'] as String?, status: e.response?.statusCode);
      }
      final offline = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout;
      throw ApiException(offline ? '서버에 연결할 수 없어요. 네트워크를 확인해 주세요' : '요청에 실패했어요. 잠시 후 다시 시도해 주세요');
    }
  }

  @override
  Future<SearchResult> routeSearch({
    required LatLng origin,
    required LatLng destination,
    required Fuel fuel,
    double? liters,
    int? amountKrw,
    double? kmpl,
    String priority = 'recommend',
  }) =>
      _call(
        () => _dio.post('/v1/route-search', data: {
          'origin': {'lat': origin.lat, 'lng': origin.lng},
          'destination': {'lat': destination.lat, 'lng': destination.lng},
          'fuel': fuel.api,
          'liters': ?liters,
          'amount_krw': ?amountKrw,
          'kmpl': ?kmpl,
          'priority': priority,
        }),
        (d) => SearchResult.fromJson(d as Map<String, dynamic>),
      );

  @override
  Future<SearchResult> nearby({
    required LatLng at,
    required int radiusM,
    required Fuel fuel,
    double? liters,
    int? amountKrw,
    double? kmpl,
  }) =>
      _call(
        () => _dio.get('/v1/nearby', queryParameters: {
          'lat': at.lat,
          'lng': at.lng,
          'radius_m': radiusM,
          'fuel': fuel.api,
          'liters': ?liters,
          'amount_krw': ?amountKrw,
          'kmpl': ?kmpl,
        }),
        (d) => SearchResult.fromJson(d as Map<String, dynamic>),
      );

  @override
  Future<StationDetail> station(String id) => _call(
        () => _dio.get('/v1/stations/$id'),
        (d) => StationDetail.fromJson(d as Map<String, dynamic>),
      );

  @override
  Future<List<Place>> places(String query, {LatLng? near}) => _call(
        () => _dio.get('/v1/places', queryParameters: {
          'q': query,
          if (near != null) 'lat': near.lat,
          if (near != null) 'lng': near.lng,
        }),
        (d) => [for (final p in (d as List)) Place.fromJson(p as Map<String, dynamic>)],
      );
}
