import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/reminder_timezone_store.dart';
import '../domain/reminder_timezone.dart';

final reminderTimezoneProvider =
    AsyncNotifierProvider<ReminderTimezoneController, ReminderTimezoneMode>(
      ReminderTimezoneController.new,
    );

class ReminderTimezoneController extends AsyncNotifier<ReminderTimezoneMode> {
  final ReminderTimezoneStore _store = ReminderTimezoneStore();

  @override
  Future<ReminderTimezoneMode> build() => _store.load();

  Future<void> setMode(ReminderTimezoneMode mode) async {
    state = AsyncData(mode);
    await _store.save(mode);
  }
}
