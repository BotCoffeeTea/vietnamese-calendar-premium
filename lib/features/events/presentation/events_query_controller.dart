import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../calendar/domain/calendar_event_filter.dart';
import '../data/events_query_store.dart';
import '../domain/event_list_query.dart';
import '../domain/event_list_sort.dart';
import '../domain/event_models.dart';

final eventsQueryProvider =
    AsyncNotifierProvider<EventsQueryController, EventListQuery>(
      EventsQueryController.new,
    );

class EventsQueryController extends AsyncNotifier<EventListQuery> {
  final EventsQueryStore _store = EventsQueryStore();

  @override
  Future<EventListQuery> build() => _store.load();

  Future<void> _apply(EventListQuery next) async {
    state = AsyncData(next);
    await _store.save(next);
  }

  Future<void> toggleType(CalendarEventTypeFilter value) async {
    final current = state.valueOrNull ?? EventListQuery.defaults;
    await _apply(current.toggleType(value));
  }

  Future<void> toggleSource(CalendarEventSourceFilter value) async {
    final current = state.valueOrNull ?? EventListQuery.defaults;
    await _apply(current.toggleSource(value));
  }

  Future<void> toggleCategory(EventCategory value) async {
    final current = state.valueOrNull ?? EventListQuery.defaults;
    await _apply(current.toggleCategory(value));
  }

  Future<void> setSort(EventListSort sort) async {
    final current = state.valueOrNull ?? EventListQuery.defaults;
    await _apply(current.withSort(sort));
  }

  Future<void> clearFilter() async {
    final current = state.valueOrNull ?? EventListQuery.defaults;
    await _apply(current.clearFilter());
  }
}
