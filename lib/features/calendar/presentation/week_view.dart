import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/domain/event_recurrence.dart';
import '../domain/calendar_event_filter.dart';
import '../domain/holidays.dart';
import '../domain/solar_date.dart';
import '../domain/vietnam_calendar_engine.dart';
import 'calendar_event_filter_controller.dart';
import 'day_detail_screen.dart';

class WeekView extends ConsumerWidget {
  const WeekView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = ref.watch(selectedDateProvider);
    final eventsAsync = ref.watch(eventsProvider);
    final filter =
        ref.watch(calendarEventFilterProvider).valueOrNull ??
        CalendarEventFilter.none;
    final today = SolarDate.fromDateTime(DateTime.now());
    final days = VietnamCalendarEngine.weekContaining(selected);
    final first = days.first;
    final last = days.last;

    final holidayDates = <String>{};
    for (final holidayYear in <int>{first.year, last.year}) {
      if (holidayYear < VietnamCalendarEngine.minYear ||
          holidayYear > VietnamCalendarEngine.maxYear) {
        continue;
      }
      for (final holiday in VietnamHolidays.forSolarYear(holidayYear)) {
        holidayDates.add(holiday.date.iso);
      }
    }

    final eventCount = <String, int>{};
    for (final event in eventsAsync.valueOrNull ?? const []) {
      if (!filter.matches(event)) continue;
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        first,
        last,
      );
      for (final occurrence in occurrences) {
        eventCount[occurrence.iso] = (eventCount[occurrence.iso] ?? 0) + 1;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Tuần trước',
              onPressed: () => _shiftWeek(ref, selected, -7),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    '${first.display} – ${last.display}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    'Tuần ${_weekNumber(first)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Tuần sau',
              onPressed: () => _shiftWeek(ref, selected, 7),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final day in days) ...[
          _WeekDayCard(
            date: day,
            selected: day == selected,
            today: day == today,
            hasHoliday: holidayDates.contains(day.iso),
            eventCount: eventCount[day.iso] ?? 0,
            onTap: () {
              ref.read(selectedDateProvider.notifier).state = day;
            },
            onLongPress: () {
              ref.read(selectedDateProvider.notifier).state = day;
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => DayDetailScreen(date: day),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
        Text(
          'Chạm để chọn ngày, nhấn giữ để xem chi tiết ngày.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  int _weekNumber(SolarDate date) {
    final firstDayOfYear = DateTime.utc(date.year, 1, 1);
    final days = date.toDateTime().difference(firstDayOfYear).inDays;
    return ((days + firstDayOfYear.weekday - 1) ~/ 7) + 1;
  }

  void _shiftWeek(WidgetRef ref, SolarDate selected, int delta) {
    final next = selected.addDays(delta);
    if (!VietnamCalendarEngine.isSupportedSolarDate(next)) return;
    ref.read(selectedDateProvider.notifier).state = next;
  }
}

class _WeekDayCard extends StatelessWidget {
  const _WeekDayCard({
    required this.date,
    required this.selected,
    required this.today,
    required this.hasHoliday,
    required this.eventCount,
    required this.onTap,
    required this.onLongPress,
  });

  final SolarDate date;
  final bool selected;
  final bool today;
  final bool hasHoliday;
  final int eventCount;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final almanac = VietnamCalendarEngine.almanacFor(date);

    return SurfaceCard(
      onTap: onTap,
      semanticLabel: 'Ngày ${date.display}, âm lịch ${lunar.display}',
      backgroundColor: selected ? scheme.primaryContainer : null,
      borderColor: selected ? scheme.primary : null,
      padding: const EdgeInsets.all(14),
      child: GestureDetector(
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: Row(
          children: [
            Container(
              width: 54,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color:
                    selected
                        ? scheme.primary
                        : today
                        ? scheme.secondaryContainer
                        : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${date.day}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: selected ? scheme.onPrimary : scheme.onSurface,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'T${date.month}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color:
                            selected
                                ? scheme.onPrimary.withValues(alpha: 0.9)
                                : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        VietnamCalendarEngine.weekdayLabel(date.weekday),
                        style: theme.textTheme.titleMedium,
                      ),
                      if (today)
                        _TinyChip(
                          label: 'Hôm nay',
                          color: scheme.secondaryContainer,
                          foreground: scheme.onSecondaryContainer,
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Âm lịch: ${lunar.day} ${VietnamCalendarEngine.lunarMonthDisplay(lunar.month, isLeap: lunar.isLeap)}/${lunar.year}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Text(
                        'Ngày ${almanac.dayCanChi.name}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Trực ${almanac.truc.name}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  if (hasHoliday || eventCount > 0) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (hasHoliday)
                          _TinyChip(
                            label: 'Ngày lễ',
                            color: scheme.secondaryContainer,
                            foreground: scheme.onSecondaryContainer,
                          ),
                        if (eventCount > 0)
                          _TinyChip(
                            label: '$eventCount sự kiện',
                            color: scheme.primaryContainer,
                            foreground: scheme.onPrimaryContainer,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

class _TinyChip extends StatelessWidget {
  const _TinyChip({
    required this.label,
    required this.color,
    required this.foreground,
  });

  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
