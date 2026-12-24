import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/domain/app_settings.dart';
import '../../features/settings/presentation/settings_controller.dart';
import '../../features/weather/data/weather_repository.dart';
import '../../features/weather/data/weather_service.dart';
import '../../features/weather/domain/weather_models.dart';
import 'core_providers.dart';

final weatherServiceProvider = Provider<WeatherService>((ref) {
  return WeatherService();
});

final weatherRepositoryProvider = Provider<WeatherRepository>((ref) {
  return WeatherRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(weatherServiceProvider),
  );
});

final weatherProvider = FutureProvider.autoDispose<WeatherData?>((ref) async {
  final settings =
      ref.watch(settingsProvider).valueOrNull ?? AppSettings.defaults;
  if (!settings.weatherEnabled) return null;
  return ref
      .watch(weatherRepositoryProvider)
      .getWeather(
        latitude: settings.weatherLatitude,
        longitude: settings.weatherLongitude,
        locationName: settings.weatherLocationName,
      );
});
