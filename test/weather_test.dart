import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/features/weather/data/weather_repository.dart';
import 'package:vietnamese_calendar_premium/features/weather/data/weather_service.dart';
import 'package:vietnamese_calendar_premium/features/weather/domain/weather_models.dart';

WeatherData sampleWeather({DateTime? fetchedAt}) {
  return WeatherData(
    locationName: 'Hà Nội',
    latitude: 21.0278,
    longitude: 105.8342,
    fetchedAt: fetchedAt ?? DateTime(2024, 5, 12, 8, 30),
    current: const CurrentWeather(
      temperatureC: 25.4,
      feelsLikeC: 27.0,
      humidityPercent: 70,
      windSpeedKmh: 5.2,
      weatherCode: 1,
    ),
    daily: <DailyForecast>[
      DailyForecast(
        date: DateTime(2024, 5, 12),
        weatherCode: 1,
        maxTemperatureC: 30.2,
        minTemperatureC: 22.1,
      ),
      DailyForecast(
        date: DateTime(2024, 5, 13),
        weatherCode: 61,
        maxTemperatureC: 28.4,
        minTemperatureC: 21.0,
      ),
    ],
  );
}

http.Response jsonResponse(Object body, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: <String, String>{
      'content-type': 'application/json; charset=utf-8',
    },
  );
}

class _FakeWeatherService extends WeatherService {
  _FakeWeatherService({required this.onFetch})
      : super(
          client: MockClient(
            (_) async => http.Response('{}', 500),
          ),
        );

  Future<WeatherData> Function() onFetch;
  int fetchCalls = 0;

  @override
  Future<WeatherData> fetchWeather({
    required double latitude,
    required double longitude,
    required String locationName,
  }) {
    fetchCalls++;
    return onFetch();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(sqfliteFfiInit);

  test('phân tích dữ liệu Open-Meteo hiện tại và dự báo', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'api.open-meteo.com');
      expect(request.url.queryParameters['timezone'], 'Asia/Ho_Chi_Minh');
      expect(request.url.queryParameters['forecast_days'], '7');
      return jsonResponse(<String, Object?>{
        'current': <String, Object?>{
          'temperature_2m': 25.4,
          'relative_humidity_2m': 70,
          'apparent_temperature': 27.0,
          'weather_code': 1,
          'wind_speed_10m': 5.2,
        },
        'daily': <String, Object?>{
          'time': <String>['2024-05-12', '2024-05-13'],
          'weather_code': <int>[1, 61],
          'temperature_2m_max': <double>[30.2, 28.4],
          'temperature_2m_min': <double>[22.1, 21.0],
        },
      });
    });
    final service = WeatherService(client: client);
    final data = await service.fetchWeather(
      latitude: 21.0278,
      longitude: 105.8342,
      locationName: 'Hà Nội',
    );

    expect(data.locationName, 'Hà Nội');
    expect(data.current.temperatureC, 25.4);
    expect(data.current.description, 'Gần như quang');
    expect(data.current.humidityPercent, 70);
    expect(data.current.windSpeedKmh, 5.2);
    expect(data.daily.length, 2);
    expect(data.daily.first.description, 'Gần như quang');
    expect(data.daily.last.description, 'Mưa nhẹ');
    expect(data.daily.last.maxTemperatureC, 28.4);
    expect(data.isStale, isFalse);
  });

  test('tìm địa điểm Open-Meteo Geocoding', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'geocoding-api.open-meteo.com');
      expect(request.url.queryParameters['language'], 'vi');
      return jsonResponse(<String, Object?>{
        'results': <Object?>[
          <String, Object?>{
            'name': 'Hà Nội',
            'admin1': 'Hà Nội',
            'country': 'Việt Nam',
            'latitude': 21.0278,
            'longitude': 105.8342,
          },
        ],
      });
    });
    final service = WeatherService(client: client);
    final results = await service.searchLocations('Hà Nội');
    expect(results.length, 1);
    expect(results.first.name, 'Hà Nội');
    expect(results.first.latitude, 21.0278);
    expect(results.first.longitude, 105.8342);
  });

  test('báo lỗi có cấu trúc khi máy chủ thời tiết lỗi', () async {
    final client = MockClient((_) async => jsonResponse(<String, Object?>{
          'error': true,
        }, status: 500));
    final service = WeatherService(client: client);
    await expectLater(
      service.fetchWeather(
        latitude: 21.0278,
        longitude: 105.8342,
        locationName: 'Hà Nội',
      ),
      throwsA(isA<WeatherException>()),
    );
  });

  test('repository cache thời tiết và trả cache cũ khi mất mạng', () async {
    final appDb = AppDatabase(
      databasePath: ':memory:',
      databaseFactoryOverride: databaseFactoryFfi,
    );
    final service = _FakeWeatherService(
      onFetch: () async => sampleWeather(),
    );
    final repository = WeatherRepository(appDb, service);

    final first = await repository.getWeather(
      latitude: 21.0278,
      longitude: 105.8342,
      locationName: 'Hà Nội',
    );
    expect(first.isStale, isFalse);
    expect(service.fetchCalls, 1);

    final cached = await repository.getWeather(
      latitude: 21.0278,
      longitude: 105.8342,
      locationName: 'Hà Nội',
    );
    expect(cached.current.temperatureC, 25.4);
    expect(cached.isStale, isFalse);
    expect(service.fetchCalls, 1);

    service.onFetch = () async => throw const WeatherException('Mất mạng');
    final stale = await repository.getWeather(
      latitude: 21.0278,
      longitude: 105.8342,
      locationName: 'Hà Nội',
      forceRefresh: true,
    );
    expect(stale.current.temperatureC, 25.4);
    expect(stale.isStale, isTrue);
    expect(service.fetchCalls, 2);

    await expectLater(
      repository.getWeather(
        latitude: 16.0544,
        longitude: 108.2022,
        locationName: 'Đà Nẵng',
      ),
      throwsA(isA<WeatherException>()),
    );
    await appDb.close();
  });
}
