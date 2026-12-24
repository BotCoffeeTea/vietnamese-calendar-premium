import 'package:flutter/foundation.dart';

@immutable
class CurrentWeather {
  const CurrentWeather({
    required this.temperatureC,
    required this.feelsLikeC,
    required this.humidityPercent,
    required this.windSpeedKmh,
    required this.weatherCode,
  });

  final double temperatureC;
  final double feelsLikeC;
  final int humidityPercent;
  final double windSpeedKmh;
  final int weatherCode;

  String get description => weatherCodeDescription(weatherCode);

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'temperatureC': temperatureC,
      'feelsLikeC': feelsLikeC,
      'humidityPercent': humidityPercent,
      'windSpeedKmh': windSpeedKmh,
      'weatherCode': weatherCode,
    };
  }

  factory CurrentWeather.fromJson(Map<String, Object?> json) {
    return CurrentWeather(
      temperatureC: (json['temperatureC'] as num).toDouble(),
      feelsLikeC: (json['feelsLikeC'] as num).toDouble(),
      humidityPercent: (json['humidityPercent'] as num).toInt(),
      windSpeedKmh: (json['windSpeedKmh'] as num).toDouble(),
      weatherCode: (json['weatherCode'] as num).toInt(),
    );
  }
}

@immutable
class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.weatherCode,
    required this.maxTemperatureC,
    required this.minTemperatureC,
  });

  final DateTime date;
  final int weatherCode;
  final double maxTemperatureC;
  final double minTemperatureC;

  String get description => weatherCodeDescription(weatherCode);

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'date': date.toIso8601String(),
      'weatherCode': weatherCode,
      'maxTemperatureC': maxTemperatureC,
      'minTemperatureC': minTemperatureC,
    };
  }

  factory DailyForecast.fromJson(Map<String, Object?> json) {
    return DailyForecast(
      date: DateTime.parse(json['date']! as String),
      weatherCode: (json['weatherCode'] as num).toInt(),
      maxTemperatureC: (json['maxTemperatureC'] as num).toDouble(),
      minTemperatureC: (json['minTemperatureC'] as num).toDouble(),
    );
  }
}

@immutable
class WeatherData {
  const WeatherData({
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.fetchedAt,
    required this.current,
    required this.daily,
    this.isStale = false,
  });

  final String locationName;
  final double latitude;
  final double longitude;
  final DateTime fetchedAt;
  final CurrentWeather current;
  final List<DailyForecast> daily;
  final bool isStale;

  WeatherData copyWith({bool? isStale}) {
    return WeatherData(
      locationName: locationName,
      latitude: latitude,
      longitude: longitude,
      fetchedAt: fetchedAt,
      current: current,
      daily: daily,
      isStale: isStale ?? this.isStale,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'locationName': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'fetchedAt': fetchedAt.toIso8601String(),
      'current': current.toJson(),
      'daily': daily.map((item) => item.toJson()).toList(),
    };
  }

  factory WeatherData.fromJson(Map<String, Object?> json) {
    final dailyRaw = json['daily'];
    final daily =
        dailyRaw is List<Object?>
            ? dailyRaw
                .whereType<Map<Object?, Object?>>()
                .map(
                  (item) => DailyForecast.fromJson(
                    item.map((key, value) => MapEntry(key.toString(), value)),
                  ),
                )
                .toList(growable: false)
            : const <DailyForecast>[];
    return WeatherData(
      locationName: (json['locationName'] ?? '') as String,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      fetchedAt:
          DateTime.tryParse((json['fetchedAt'] ?? '') as String) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      current: CurrentWeather.fromJson(
        (json['current']! as Map<Object?, Object?>).map(
          (key, value) => MapEntry(key.toString(), value),
        ),
      ),
      daily: daily,
    );
  }
}

@immutable
class WeatherLocation {
  const WeatherLocation({
    required this.name,
    required this.region,
    required this.country,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final String region;
  final String country;
  final double latitude;
  final double longitude;

  String get displayName {
    final parts =
        <String>[
          name,
          region,
          country,
        ].where((part) => part.trim().isNotEmpty).toList();
    return parts.join(', ');
  }
}

String weatherCodeDescription(int code) {
  switch (code) {
    case 0:
      return 'Trời quang';
    case 1:
      return 'Gần như quang';
    case 2:
      return 'Có mây rải rác';
    case 3:
      return 'Nhiều mây';
    case 45:
    case 48:
      return 'Sương mù';
    case 51:
    case 53:
    case 55:
      return 'Mưa phùn';
    case 56:
    case 57:
      return 'Mưa phùn đóng băng';
    case 61:
      return 'Mưa nhẹ';
    case 63:
      return 'Mưa vừa';
    case 65:
      return 'Mưa lớn';
    case 66:
    case 67:
      return 'Mưa đóng băng';
    case 71:
      return 'Tuyết nhẹ';
    case 73:
      return 'Tuyết vừa';
    case 75:
      return 'Tuyết dày';
    case 77:
      return 'Hạt tuyết';
    case 80:
      return 'Mưa rào nhẹ';
    case 81:
      return 'Mưa rào vừa';
    case 82:
      return 'Mưa rào lớn';
    case 85:
    case 86:
      return 'Mưa tuyết rào';
    case 95:
      return 'Giông';
    case 96:
    case 99:
      return 'Giông có mưa đá';
    default:
      return 'Thời tiết mã $code';
  }
}
