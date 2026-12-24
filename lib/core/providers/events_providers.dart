import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/calendar/domain/solar_date.dart';
import '../../features/events/data/event_repository.dart';
import '../../features/events/data/reminder_scheduler.dart';
import '../../features/events/domain/event_models.dart';
import '../../features/events/domain/event_occurrence.dart';
import 'core_providers.dart';

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(appDatabaseProvider));
});

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) {
  return ReminderScheduler(
    ref.watch(appDatabaseProvider),
    ref.watch(eventRepositoryProvider),
  );
});

final eventsProvider = FutureProvider<List<AppEvent>>((ref) async {
  return ref.watch(eventRepositoryProvider).getAll();
});

final occurrencesOnDateProvider =
    FutureProvider.family<List<EventOccurrence>, SolarDate>((ref, date) async {
      return ref.watch(eventRepositoryProvider).occurrencesOn(date);
    });

final upcomingEventsProvider = FutureProvider<List<EventOccurrence>>((
  ref,
) async {
  final today = _today();
  return ref
      .watch(eventRepositoryProvider)
      .upcoming(from: today, days: 365, limit: 100);
});

SolarDate _today() => SolarDate.fromDateTime(DateTime.now());
