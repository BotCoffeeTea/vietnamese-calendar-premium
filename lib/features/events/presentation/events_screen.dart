import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../domain/event_list_query.dart';
import '../domain/event_list_sort.dart';
import '../domain/event_models.dart';
import '../domain/event_occurrence.dart';
import '../domain/event_recurrence.dart';
import 'event_countdown_card.dart';
import 'event_editor_screen.dart';
import 'events_query_bar.dart';
import 'events_query_controller.dart';
import 'events_year_screen.dart';

class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  String _query = '';
  bool _showUpcoming = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final upcoming = ref.watch(upcomingEventsProvider);
    final allEvents = ref.watch(eventsProvider);
    final query =
        ref.watch(eventsQueryProvider).valueOrNull ?? EventListQuery.defaults;
    final upcomingValue = upcoming.valueOrNull;
    final allValue = allEvents.valueOrNull;
    final int matchingCount;
    if (_showUpcoming) {
      matchingCount =
          upcomingValue == null
              ? 0
              : query.filter.filterOccurrences(upcomingValue).length;
    } else {
      matchingCount =
          allValue == null ? 0 : query.filter.apply(allValue).length;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sự kiện',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Sự kiện trong năm',
            onPressed: _openEventsYear,
            icon: const Icon(Icons.event_note_outlined),
          ),
          IconButton(
            tooltip: 'Thêm sự kiện',
            onPressed: _openEditor,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'events_add_fab',
        onPressed: _openEditor,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Tìm sự kiện, ngày giỗ, sinh nhật…',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<bool>(
                        segments: const <ButtonSegment<bool>>[
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('Sắp tới'),
                            icon: Icon(Icons.upcoming_outlined),
                          ),
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('Tất cả'),
                            icon: Icon(Icons.list_alt_rounded),
                          ),
                        ],
                        selected: <bool>{_showUpcoming},
                        onSelectionChanged: (values) {
                          setState(() => _showUpcoming = values.first);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  EventsQueryBar(matchingCount: matchingCount),
                ],
              ),
            ),
            Expanded(
              child:
                  _showUpcoming
                      ? upcoming.when(
                        loading: () => const LoadingView(),
                        error:
                            (error, _) => ErrorView(
                              message: 'Không tải được sự kiện: $error',
                              onRetry:
                                  () => ref.invalidate(upcomingEventsProvider),
                            ),
                        data:
                            (items) => _buildUpcomingList(items, theme, query),
                      )
                      : allEvents.when(
                        loading: () => const LoadingView(),
                        error:
                            (error, _) => ErrorView(
                              message: 'Không tải được sự kiện: $error',
                              onRetry: () => ref.invalidate(eventsProvider),
                            ),
                        data: (events) => _buildAllList(events, theme, query),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  List<EventOccurrence> _filterOccurrences(List<EventOccurrence> items) {
    final normalized = _query.trim().toLowerCase();
    if (normalized.isEmpty) return items;
    return items
        .where((item) {
          final text =
              '${item.event.title} ${item.event.description} '
                      '${item.event.kind.label} ${item.event.category.label}'
                  .toLowerCase();
          return text.contains(normalized);
        })
        .toList(growable: false);
  }

  List<AppEvent> _filterEvents(List<AppEvent> events) {
    final normalized = _query.trim().toLowerCase();
    if (normalized.isEmpty) return events;
    return events
        .where((event) {
          final text =
              '${event.title} ${event.description} '
                      '${event.kind.label} ${event.category.label}'
                  .toLowerCase();
          return text.contains(normalized);
        })
        .toList(growable: false);
  }

  Widget _buildUpcomingList(
    List<EventOccurrence> items,
    ThemeData theme,
    EventListQuery query,
  ) {
    final today = SolarDate.fromDateTime(DateTime.now());
    final filtered = sortEventOccurrences(
      _filterOccurrences(query.filter.filterOccurrences(items)),
      query.sort,
    );
    if (filtered.isEmpty) {
      final filterActive = query.hasActiveFilter;
      final searchEmpty = _query.trim().isEmpty;
      final String title;
      final String message;
      if (filterActive && searchEmpty) {
        title = 'Không có sự kiện khớp bộ lọc';
        message = 'Thử bỏ bớt điều kiện lọc hoặc xem danh sách tất cả sự kiện.';
      } else if (!searchEmpty) {
        title = 'Không tìm thấy sự kiện';
        message = 'Thử từ khóa khác hoặc xem danh sách tất cả sự kiện.';
      } else {
        title = 'Chưa có sự kiện sắp tới';
        message =
            'Thêm sinh nhật, ngày giỗ, kỷ niệm hoặc nhắc việc để ứng '
            'dụng nhắc bạn đúng ngày.';
      }
      return RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(upcomingEventsProvider);
          await ref.read(upcomingEventsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
          children: [
            EventCountdownCard(today: today),
            const SizedBox(height: 28),
            EmptyState(
              icon: Icons.event_available_rounded,
              title: title,
              message: message,
              action: FilledButton.icon(
                onPressed: _openEditor,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Thêm sự kiện'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(upcomingEventsProvider);
        await ref.read(upcomingEventsProvider.future);
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        itemCount: filtered.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return EventCountdownCard(today: today);
          }
          final occurrence = filtered[index - 1];
          final event = occurrence.event;
          final lunar = occurrence.lunarDate;
          return SurfaceCard(
            semanticLabel:
                '${event.title}, ${event.kind.label}, ${event.category.label}, '
                'âm lịch ${lunar.display}; sửa sự kiện',
            onTap: () => _openEditor(existing: event),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DateBadge(occurrence: occurrence),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event.title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        '${event.kind.label} • ${event.category.label}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Âm lịch: ${lunar.display}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (event.description.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          event.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAllList(
    List<AppEvent> events,
    ThemeData theme,
    EventListQuery query,
  ) {
    final today = SolarDate.fromDateTime(DateTime.now());
    final filtered = sortAppEvents(
      _filterEvents(query.filter.apply(events)),
      query.sort,
      today: today,
    );
    if (filtered.isEmpty) {
      final filterActive = query.hasActiveFilter;
      final searchEmpty = _query.trim().isEmpty;
      final String title;
      final String message;
      if (filterActive && searchEmpty) {
        title = 'Không có sự kiện khớp bộ lọc';
        message = 'Thử bỏ bớt điều kiện lọc để xem tất cả sự kiện.';
      } else if (!searchEmpty) {
        title = 'Không tìm thấy sự kiện';
        message = 'Thử từ khóa khác.';
      } else {
        title = 'Chưa có sự kiện nào';
        message = 'Sự kiện của bạn được lưu trong SQLite và hoạt động offline.';
      }
      return RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(eventsProvider);
          await ref.read(eventsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
          children: [
            EventCountdownCard(today: today),
            const SizedBox(height: 28),
            EmptyState(
              icon: Icons.event_busy_rounded,
              title: title,
              message: message,
              action: FilledButton.icon(
                onPressed: _openEditor,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Thêm sự kiện'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(eventsProvider);
        await ref.read(eventsProvider.future);
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
        itemCount: filtered.length + 1,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return EventCountdownCard(today: today);
          }
          final event = filtered[index - 1];
          final next = EventRecurrence.nextOccurrence(event, today);
          return SurfaceCard(
            semanticLabel:
                '${event.title}, ${next == null ? 'không còn lần lặp' : 'lần tới ${next.display}'}; '
                'sửa sự kiện',
            onTap: () => _openEditor(existing: event),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _iconForKind(event.kind),
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(event.title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        '${event.kind.label} • ${event.category.label}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        next == null
                            ? 'Không còn lần lặp nào trong phạm vi lịch.'
                            : 'Lần tới: ${next.display} '
                                '(${VietnamCalendarEngine.weekdayLabel(next.weekday)})',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          );
        },
      ),
    );
  }

  IconData _iconForKind(EventKind kind) {
    switch (kind) {
      case EventKind.birthday:
        return Icons.cake_outlined;
      case EventKind.deathAnniversary:
        return Icons.local_florist_outlined;
      case EventKind.anniversary:
        return Icons.favorite_border_rounded;
      case EventKind.lunarEvent:
        return Icons.nights_stay_outlined;
      case EventKind.solarEvent:
        return Icons.wb_sunny_outlined;
      case EventKind.other:
        return Icons.event_note_rounded;
    }
  }

  void _openEventsYear() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const EventsYearScreen()),
    );
  }

  Future<void> _openEditor({AppEvent? existing}) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder:
            (_) => EventEditorScreen(
              event: existing,
              initialDate: ref.read(selectedDateProvider),
            ),
      ),
    );
    if (result == true) {
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
    }
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.occurrence});

  final EventOccurrence occurrence;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 54,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${occurrence.date.day}',
              style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'T${occurrence.date.month}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
