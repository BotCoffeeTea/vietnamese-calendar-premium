import '../../settings/data/settings_store.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/firebase_sync_remote.dart';

/// Lưu thiết lập ứng dụng trong SharedPreferences và đồng bộ như một bản ghi.
class SharedPreferencesSettingsStore implements SyncSettingsStore {
  SharedPreferencesSettingsStore([SettingsStore? store])
      : _store = store ?? SettingsStore();

  final SettingsStore _store;

  @override
  Future<Map<String, Object?>> readSettings() async {
    return (await _store.load()).toJson();
  }

  @override
  Future<void> writeSettings(Map<String, Object?> values) async {
    await _store.save(AppSettings.fromJson(values));
  }
}
