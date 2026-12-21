import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/settings_store.dart';
import '../domain/app_settings.dart';

final settingsProvider =
    AsyncNotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends AsyncNotifier<AppSettings> {
  final SettingsStore _store = SettingsStore();

  @override
  Future<AppSettings> build() => _store.load();

  Future<void> saveSettings(AppSettings next) async {
    state = AsyncData(next);
    await _store.save(next);
  }

  Future<void> updateWith(AppSettings Function(AppSettings) updater) async {
    final current = state.valueOrNull ?? AppSettings.defaults;
    await saveSettings(updater(current));
  }
}
