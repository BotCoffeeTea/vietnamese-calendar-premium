import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/widget_models.dart';

/// Lưu hồ sơ cấu hình widget trên thiết bị, riêng cho từng kích thước/widget.
///
/// Khóa SharedPreferences riêng, không nằm trong AppSettings hay dữ liệu đồng bộ
/// E2EE; mỗi hồ sơ được lưu độc lập nên không ghi đè hồ sơ của widget khác.
class WidgetConfigStore {
  static const String prefsKey = 'widget_configs_v1';

  Future<Map<String, WidgetConfig>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final profiles = <String, WidgetConfig>{};
    for (final size in WidgetSize.values) {
      profiles[WidgetConfig.profileIdForSize(size)] = WidgetConfig.defaultsFor(
        size,
      );
    }
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.trim().isEmpty) return profiles;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<Object?, Object?>) return profiles;
      for (final entry in decoded.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value is! Map<Object?, Object?>) continue;
        final map = value.map(
          (mapKey, mapValue) => MapEntry(mapKey.toString(), mapValue),
        );
        final config = WidgetConfig.fromJson(map);
        profiles[key] = config;
      }
    } catch (_) {
      // Dữ liệu cấu hình hỏng: dùng lại mặc định từng kích thước.
    }
    return profiles;
  }

  Future<WidgetConfig> loadProfile(WidgetConfig config) async {
    final profiles = await loadAll();
    return profiles[config.profileId] ??
        WidgetConfig.defaultsFor(
          config.size,
        ).copyWith(profileId: config.profileId);
  }

  Future<void> saveProfile(WidgetConfig config) async {
    final profiles = await loadAll();
    profiles[config.profileId] = config;
    await saveAll(profiles);
  }

  Future<void> saveAll(Map<String, WidgetConfig> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = <String, Object?>{};
    for (final entry in profiles.entries) {
      encoded[entry.key] = entry.value.toJson();
    }
    await prefs.setString(prefsKey, jsonEncode(encoded));
  }
}
