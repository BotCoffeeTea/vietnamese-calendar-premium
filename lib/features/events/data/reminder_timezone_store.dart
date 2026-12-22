import 'package:shared_preferences/shared_preferences.dart';

import '../domain/reminder_timezone.dart';

/// Lưu lựa chọn múi giờ nhắc trên thiết bị.
///
/// Khóa SharedPreferences riêng, tách khỏi `AppSettings` để không đi vào bản
/// ghi cài đặt đồng bộ E2EE và không đổi dữ liệu sự kiện/nhắc đã lưu.
class ReminderTimezoneStore {
  static const String prefsKey = 'reminder_timezone_mode';

  Future<ReminderTimezoneMode> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReminderTimezoneMode.fromName(prefs.getString(prefsKey));
  }

  Future<void> save(ReminderTimezoneMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, mode.name);
  }
}
