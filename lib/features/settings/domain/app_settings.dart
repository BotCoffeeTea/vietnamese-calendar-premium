import 'package:flutter/material.dart';

class AppSettings {
  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.fontScale = 1.0,
    this.notificationsEnabled = true,
    this.weatherEnabled = true,
    this.weatherAutoLocation = false,
    this.weatherLatitude = 21.0278,
    this.weatherLongitude = 105.8342,
    this.weatherLocationName = 'Hà Nội',
  });

  static const AppSettings defaults = AppSettings();

  final ThemeMode themeMode;
  final double fontScale;
  final bool notificationsEnabled;
  final bool weatherEnabled;
  final bool weatherAutoLocation;
  final double weatherLatitude;
  final double weatherLongitude;
  final String weatherLocationName;

  AppSettings copyWith({
    ThemeMode? themeMode,
    double? fontScale,
    bool? notificationsEnabled,
    bool? weatherEnabled,
    bool? weatherAutoLocation,
    double? weatherLatitude,
    double? weatherLongitude,
    String? weatherLocationName,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      fontScale: fontScale ?? this.fontScale,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      weatherEnabled: weatherEnabled ?? this.weatherEnabled,
      weatherAutoLocation: weatherAutoLocation ?? this.weatherAutoLocation,
      weatherLatitude: weatherLatitude ?? this.weatherLatitude,
      weatherLongitude: weatherLongitude ?? this.weatherLongitude,
      weatherLocationName: weatherLocationName ?? this.weatherLocationName,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'themeMode': themeMode.name,
      'fontScale': fontScale,
      'notificationsEnabled': notificationsEnabled,
      'weatherEnabled': weatherEnabled,
      'weatherAutoLocation': weatherAutoLocation,
      'weatherLatitude': weatherLatitude,
      'weatherLongitude': weatherLongitude,
      'weatherLocationName': weatherLocationName,
    };
  }

  factory AppSettings.fromJson(Map<String, Object?> json) {
    return AppSettings(
      themeMode: ThemeMode.values.firstWhere(
        (value) => value.name == json['themeMode'],
        orElse: () => ThemeMode.system,
      ),
      fontScale:
          ((json['fontScale'] as num?)?.toDouble() ?? 1.0)
              .clamp(0.85, 1.4)
              .toDouble(),
      notificationsEnabled: (json['notificationsEnabled'] as bool?) ?? true,
      weatherEnabled: (json['weatherEnabled'] as bool?) ?? true,
      weatherAutoLocation: (json['weatherAutoLocation'] as bool?) ?? false,
      weatherLatitude: (json['weatherLatitude'] as num?)?.toDouble() ?? 21.0278,
      weatherLongitude:
          (json['weatherLongitude'] as num?)?.toDouble() ?? 105.8342,
      weatherLocationName: (json['weatherLocationName'] as String?) ?? 'Hà Nội',
    );
  }
}
