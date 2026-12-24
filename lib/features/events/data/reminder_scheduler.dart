import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../../core/local_data_change_notifier.dart';
import '../domain/reminder_timezone.dart';
import 'event_repository.dart';
import 'notification_service.dart';
import 'reminder_timezone_store.dart';

/// Cổng gửi thông báo nhắc; mặc định dùng plugin thông báo cục bộ.
class ReminderNotificationGateway {
  const ReminderNotificationGateway();

  Future<void> init() => NotificationService.init();

  Future<void> cancelAll() => NotificationService.cancelAll();

  Future<void> scheduleEvent({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
  }) {
    return NotificationService.scheduleEvent(
      id: id,
      title: title,
      body: body,
      scheduledAt: scheduledAt,
    );
  }
}

class ReminderScheduler {
  ReminderScheduler(
    this._database,
    this._events, {
    ReminderTimezoneStore? timezoneStore,
    ReminderNotificationGateway? notifications,
    DateTime Function()? clock,
  })  : _timezoneStore = timezoneStore ?? ReminderTimezoneStore(),
        _notifications = notifications ?? const ReminderNotificationGateway(),
        _clock = clock ?? DateTime.now;

  final AppDatabase _database;
  final EventRepository _events;
  final ReminderTimezoneStore _timezoneStore;
  final ReminderNotificationGateway _notifications;
  final DateTime Function() _clock;

  Future<void> syncAll({
    required bool enabled,
    bool notifyChange = true,
  }) async {
    await _notifications.init();
    await _notifications.cancelAll();
    final db = await _database.database;
    await db.delete('reminders');
    if (!enabled) {
      if (notifyChange) {
        LocalDataChangeNotifier.instance.notifyChanged();
      }
      return;
    }

    final now = _clock();
    final mode = await _timezoneStore.load();
    final events = await _events.getAll();
    final plans = buildReminderPlans(events: events, now: now, mode: mode);
    final timezoneLabel = mode.fullLabel(now: now);

    for (final plan in plans) {
      final event = plan.event;
      final notificationId = NotificationService.stableNotificationId(event.id);
      await _notifications.scheduleEvent(
        id: notificationId,
        title: event.title,
        body: '${event.kind.label} • ${plan.date.display} • '
            '${formatReminderClock(event.timeMinutes)} $timezoneLabel',
        scheduledAt: plan.reminderAtUtc,
      );
      await db.insert(
          'reminders',
          <String, Object?>{
            'id': 'reminder_${event.id}',
            'event_id': event.id,
            'event_source': event.source.name,
            'minutes_before': event.reminderMinutesBefore,
            'scheduled_at': plan.reminderAtUtc.millisecondsSinceEpoch,
            'notification_id': notificationId,
            'is_enabled': 1,
            'created_at': now.millisecondsSinceEpoch,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    if (notifyChange) {
      LocalDataChangeNotifier.instance.notifyChanged();
    }
  }
}
