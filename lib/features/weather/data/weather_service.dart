import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/weather_models.dart';

class WeatherService {
  WeatherService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<WeatherData> fetchWeather({
    required double latitude,
    required double longitude,
    required String locationName,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', <
      String,
      String
    >{
      'latitude': latitude.toString(),
      'longitude': longitude.toString(),
      'current':
          'temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min',
      'timezone': 'Asia/Ho_Chi_Minh',
      'forecast_days': '7',
    });
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw WeatherException(
        'Máy chủ thời tiết trả về ${response.statusCode}.',
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, Object?>) {
      throw const WeatherException('Dữ liệu thời tiết không hợp lệ.');
    }
    final currentRaw = decoded['current'];
    if (currentRaw is! Map<Object?, Object?>) {
      throw const WeatherException('Thiếu dữ liệu thời tiết hiện tại.');
    }
    final currentMap = currentRaw.map(
      (key, value) => MapEntry(key.toString(), value),
    );
    final current = CurrentWeather(
      temperatureC: _num(currentMap['temperature_2m']),
      feelsLikeC: _num(currentMap['apparent_temperature']),
      humidityPercent: _num(currentMap['relative_humidity_2m']).round(),
      windSpeedKmh: _num(currentMap['wind_speed_10m']),
      weatherCode: _num(currentMap['weather_code']).round(),
    );

    final dailyRaw = decoded['daily'];
    final daily = <DailyForecast>[];
    if (dailyRaw is Map<Object?, Object?>) {
      final dailyMap = dailyRaw.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      final times = dailyMap['time'];
      final codes = dailyMap['weather_code'];
      final maxima = dailyMap['temperature_2m_max'];
      final minima = dailyMap['temperature_2m_min'];
      if (times is List<Object?> &&
          codes is List<Object?> &&
          maxima is List<Object?> &&
          minima is List<Object?>) {
        final count = times.length;
        for (var index = 0; index < count; index++) {
          if (index >= codes.length ||
              index >= maxima.length ||
              index >= minima.length) {
            break;
          }
          final date = DateTime.tryParse('${times[index]}');
          if (date == null) continue;
          daily.add(
            DailyForecast(
              date: date,
              weatherCode: _num(codes[index]).round(),
              maxTemperatureC: _num(maxima[index]),
              minTemperatureC: _num(minima[index]),
            ),
          );
        }
      }
    }

    return WeatherData(
      locationName: locationName,
      latitude: latitude,
      longitude: longitude,
      fetchedAt: DateTime.now(),
      current: current,
      daily: daily,
    );
  }

  Future<List<WeatherLocation>> searchLocations(String query) async {
    final normalized = query.trim();
    if (normalized.isEmpty) return const <WeatherLocation>[];
    final uri = Uri.https(
      'geocoding-api.open-meteo.com',
      '/v1/search',
      <String, String>{
        'name': normalized,
        'count': '5',
        'language': 'vi',
        'format': 'json',
      },
    );
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw WeatherException('Tra cứu địa điểm lỗi ${response.statusCode}.');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, Object?>) {
      throw const WeatherException('Dữ liệu địa điểm không hợp lệ.');
    }
    final results = decoded['results'];
    if (results is! List<Object?>) return const <WeatherLocation>[];
    return results
        .whereType<Map<Object?, Object?>>()
        .map((item) {
          final map = item.map((key, value) => MapEntry(key.toString(), value));
          return WeatherLocation(
            name: (map['name'] ?? '') as String,
            region: ((map['admin1'] ?? '') as String),
            country: (map['country'] ?? '') as String,
            latitude: _num(map['latitude']),
            longitude: _num(map['longitude']),
          );
        })
        .where((location) => location.name.isNotEmpty)
        .toList(growable: false);
  }

  static double _num(Object? value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value') ?? 0;
  }
}

class WeatherException implements Exception {
  const WeatherException(this.message);

  final String message;

  @override
  String toString() => message;
}
