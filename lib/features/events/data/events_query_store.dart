import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/event_list_query.dart';

/// Lưu lựa chọn lọc và sắp xếp của tab Sự kiện trên thiết bị.
///
/// Khóa SharedPreferences riêng, tách khỏi `AppSettings` và khóa lọc của tab
/// Lịch để không đi vào bản ghi đồng bộ E2EE và không đổi dữ liệu sự kiện.
class EventsQueryStore {
  static const String prefsKey = 'events_tab_query';

  Future<EventListQuery> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return EventListQuery.defaults;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return EventListQuery.defaults;
      return EventListQuery.fromJson(decoded.cast<String, Object?>());
    } catch (_) {
      // Dữ liệu lọc/sắp xếp hỏng: quay về mặc định.
      return EventListQuery.defaults;
    }
  }

  Future<void> save(EventListQuery query) async {
    final prefs = await SharedPreferences.getInstance();
    if (query.isDefault) {
      await prefs.remove(prefsKey);
      return;
    }
    await prefs.setString(prefsKey, jsonEncode(query.toJson()));
  }
}
