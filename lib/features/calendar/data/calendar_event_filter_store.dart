import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/calendar_event_filter.dart';

/// Lưu lựa chọn bộ lọc sự kiện của tab Lịch trên thiết bị.
///
/// Khóa SharedPreferences riêng, tách khỏi `AppSettings` để lựa chọn lọc chỉ
/// nằm trên thiết bị này và không đi vào bản ghi cài đặt đồng bộ E2EE.
class CalendarEventFilterStore {
  static const String prefsKey = 'calendar_event_filter';

  Future<CalendarEventFilter> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return CalendarEventFilter.none;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return CalendarEventFilter.none;
      return CalendarEventFilter.fromJson(decoded.cast<String, Object?>());
    } catch (_) {
      // Dữ liệu lọc hỏng hoặc phiên bản khác: quay về không lọc.
      return CalendarEventFilter.none;
    }
  }

  Future<void> save(CalendarEventFilter filter) async {
    final prefs = await SharedPreferences.getInstance();
    if (!filter.isActive) {
      await prefs.remove(prefsKey);
      return;
    }
    await prefs.setString(prefsKey, jsonEncode(filter.toJson()));
  }
}
