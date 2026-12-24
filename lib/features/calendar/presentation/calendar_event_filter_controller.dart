import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../events/domain/event_models.dart';
import '../data/calendar_event_filter_store.dart';
import '../domain/calendar_event_filter.dart';

final calendarEventFilterProvider =
    AsyncNotifierProvider<CalendarEventFilterController, CalendarEventFilter>(
      CalendarEventFilterController.new,
    );

class CalendarEventFilterController extends AsyncNotifier<CalendarEventFilter> {
  final CalendarEventFilterStore _store = CalendarEventFilterStore();

  @override
  Future<CalendarEventFilter> build() => _store.load();

  Future<void> _apply(CalendarEventFilter next) async {
    state = AsyncData(next);
    await _store.save(next);
  }

  Future<void> toggleType(CalendarEventTypeFilter value) async {
    final current = state.valueOrNull ?? CalendarEventFilter.none;
    await _apply(current.toggleType(value));
  }

  Future<void> toggleSource(CalendarEventSourceFilter value) async {
    final current = state.valueOrNull ?? CalendarEventFilter.none;
    await _apply(current.toggleSource(value));
  }

  Future<void> toggleCategory(EventCategory value) async {
    final current = state.valueOrNull ?? CalendarEventFilter.none;
    await _apply(current.toggleCategory(value));
  }

  Future<void> clear() => _apply(CalendarEventFilter.none);
}
