import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../domain/weather_models.dart';
import 'weather_service.dart';

class WeatherRepository {
  WeatherRepository(this._database, this._service);

  final AppDatabase _database;
  final WeatherService _service;

  static const Duration _cacheDuration = Duration(minutes: 30);

  Future<Database> get _db => _database.database;

  Future<WeatherData> getWeather({
    required double latitude,
    required double longitude,
    required String locationName,
    bool forceRefresh = false,
  }) async {
    final locationKey =
        '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';
    final db = await _db;
    final cachedRows = await db.query(
      'weather_cache',
      where: 'location_key = ?',
      whereArgs: <Object?>[locationKey],
      limit: 1,
    );

    WeatherData? cached;
    if (cachedRows.isNotEmpty) {
      final row = cachedRows.first;
      final payload = row['payload'] as String?;
      if (payload != null) {
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, Object?>) {
            cached = WeatherData.fromJson(decoded);
          } else if (decoded is Map<Object?, Object?>) {
            cached = WeatherData.fromJson(
              decoded.map((key, value) => MapEntry(key.toString(), value)),
            );
          }
        } catch (_) {
          cached = null;
        }
      }
      final expiresAt = (row['expires_at'] as int?) ?? 0;
      if (!forceRefresh &&
          cached != null &&
          expiresAt > DateTime.now().millisecondsSinceEpoch) {
        return cached;
      }
    }

    try {
      final fresh = await _service.fetchWeather(
        latitude: latitude,
        longitude: longitude,
        locationName: locationName,
      );
      final now = DateTime.now();
      await db.insert(
        'weather_cache',
        <String, Object?>{
          'location_key': locationKey,
          'latitude': latitude,
          'longitude': longitude,
          'payload': jsonEncode(fresh.toJson()),
          'fetched_at': now.millisecondsSinceEpoch,
          'expires_at':
              now.add(_cacheDuration).millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return fresh;
    } catch (error) {
      if (cached != null) {
        return cached.copyWith(isStale: true);
      }
      rethrow;
    }
  }

  Future<List<WeatherLocation>> searchLocations(String query) {
    return _service.searchLocations(query);
  }

  Future<void> clearCache() async {
    final db = await _db;
    await db.delete('weather_cache');
  }
}
