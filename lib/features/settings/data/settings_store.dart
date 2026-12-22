import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

class SettingsStore {
  static const String _themeKey = 'theme_mode';
  static const String _fontScaleKey = 'font_scale';
  static const String _notificationsKey = 'notifications_enabled';
  static const String _weatherEnabledKey = 'weather_enabled';
  static const String _weatherAutoKey = 'weather_auto_location';
  static const String _weatherLatKey = 'weather_latitude';
  static const String _weatherLonKey = 'weather_longitude';
  static const String _weatherNameKey = 'weather_location_name';

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeValue = prefs.getString(_themeKey);
    final themeMode = switch (themeValue) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return AppSettings(
      themeMode: themeMode,
      fontScale:
          (prefs.getDouble(_fontScaleKey) ?? 1.0).clamp(0.85, 1.4).toDouble(),
      notificationsEnabled: prefs.getBool(_notificationsKey) ?? true,
      weatherEnabled: prefs.getBool(_weatherEnabledKey) ?? true,
      weatherAutoLocation: prefs.getBool(_weatherAutoKey) ?? false,
      weatherLatitude: prefs.getDouble(_weatherLatKey) ?? 21.0278,
      weatherLongitude: prefs.getDouble(_weatherLonKey) ?? 105.8342,
      weatherLocationName: prefs.getString(_weatherNameKey) ?? 'Hà Nội',
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, settings.themeMode.name);
    await prefs.setDouble(_fontScaleKey, settings.fontScale);
    await prefs.setBool(_notificationsKey, settings.notificationsEnabled);
    await prefs.setBool(_weatherEnabledKey, settings.weatherEnabled);
    await prefs.setBool(_weatherAutoKey, settings.weatherAutoLocation);
    await prefs.setDouble(_weatherLatKey, settings.weatherLatitude);
    await prefs.setDouble(_weatherLonKey, settings.weatherLongitude);
    await prefs.setString(_weatherNameKey, settings.weatherLocationName);
  }
}
