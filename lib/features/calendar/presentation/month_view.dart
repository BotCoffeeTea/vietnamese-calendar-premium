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

class MonthView extends ConsumerWidget {
  const MonthView({super.key});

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
    final year = selected.year;
    final month = selected.month;

    final firstDay = SolarDate(year: year, month: month, day: 1);
    final dayCount = SolarDate.daysInMonth(year, month);
    final leading = firstDay.weekday - 1;
    final totalCells = ((leading + dayCount + 6) ~/ 7) * 7;
    final firstCell = firstDay.addDays(-leading);
    final lastCell = firstCell.addDays(totalCells - 1);

    final holidayDates = <String>{};
    for (final holidayYear in <int>{firstCell.year, lastCell.year}) {
      if (holidayYear < VietnamCalendarEngine.minYear ||
          holidayYear > VietnamCalendarEngine.maxYear) {
        continue;
      }
      for (final holiday in VietnamHolidays.forSolarYear(holidayYear)) {
        holidayDates.add(holiday.date.iso);
      }
    }

    final eventDates = <String>{};
    final events = eventsAsync.valueOrNull ?? const [];
    for (final event in events) {
      if (!filter.matches(event)) continue;
      final occurrences = EventRecurrence.occurrencesBetween(
        event,
        firstCell,
        lastCell,
      );
      for (final occurrence in occurrences) {
        eventDates.add(occurrence.iso);
      }
    }
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final cellExtent = 58 * textScale.clamp(1.0, 2.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Tháng trước',
              onPressed: () => _shiftMonth(ref, selected, -1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'Tháng ${month.toString().padLeft(2, '0')}, $year',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(
                    'Chạm một ngày để xem chi tiết âm lịch',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Tháng sau',
              onPressed: () => _shiftMonth(ref, selected, 1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          child: Column(
            children: [
              Row(
                children: const <String>[
                      'T2',
                      'T3',
                      'T4',
                      'T5',
                      'T6',
                      'T7',
                      'CN',
                    ]
                    .map(
                      (label) => Expanded(
                        child: Center(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: totalCells,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  mainAxisExtent: cellExtent,
                ),
                itemBuilder: (context, index) {
                  final date = firstCell.addDays(index);
                  final inCurrentMonth =
                      date.month == month && date.year == year;
                  final lunar = VietnamCalendarEngine.solarToLunar(date);
                  final isSelected = date == selected;
                  final isToday = date == today;
                  final hasHoliday = holidayDates.contains(date.iso);
                  final hasEvent = eventDates.contains(date.iso);

                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: 'Ngày ${date.display}, âm lịch ${lunar.display}',
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          ref.read(selectedDateProvider.notifier).state = date;
                        },
                        onLongPress: () {
                          ref.read(selectedDateProvider.notifier).state = date;
                          Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => DayDetailScreen(date: date),
                            ),
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            color:
                                isSelected
                                    ? scheme.primary
                                    : isToday
                                    ? scheme.primaryContainer
                                    : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border:
                                isToday && !isSelected
                                    ? Border.all(
                                      color: scheme.primary,
                                      width: 1.2,
                                    )
                                    : null,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 4,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${date.day}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color:
                                        isSelected
                                            ? scheme.onPrimary
                                            : inCurrentMonth
                                            ? scheme.onSurface
                                            : scheme.onSurface.withValues(
                                              alpha: 0.35,
                                            ),
                                    fontWeight:
                                        isToday || isSelected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  lunar.day == 1
                                      ? '1/${lunar.month}${lunar.isLeap ? 'N' : ''}'
                                      : '${lunar.day}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    color:
                                        isSelected
                                            ? scheme.onPrimary.withValues(
                                              alpha: 0.92,
                                            )
                                            : inCurrentMonth
                                            ? scheme.onSurfaceVariant
                                            : scheme.onSurfaceVariant
                                                .withValues(alpha: 0.45),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              SizedBox(
                                height: 5,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    if (hasHoliday)
                                      _Dot(
                                        color:
                                            isSelected
                                                ? scheme.onPrimary
                                                : scheme.secondary,
                                      ),
                                    if (hasHoliday && hasEvent)
                                      const SizedBox(width: 2),
                                    if (hasEvent)
                                      _Dot(
                                        color:
                                            isSelected
                                                ? scheme.onPrimary
                                                : scheme.primary,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 6,
          children: [
            _LegendDot(color: scheme.secondary, label: 'Ngày lễ'),
            _LegendDot(color: scheme.primary, label: 'Sự kiện'),
          ],
        ),
      ],
    );
  }

  void _shiftMonth(WidgetRef ref, SolarDate selected, int delta) {
    final targetFirst = DateTime.utc(selected.year, selected.month + delta, 1);
    final targetYear = targetFirst.year;
    final targetMonth = targetFirst.month;
    if (targetYear < VietnamCalendarEngine.minYear ||
        targetYear > VietnamCalendarEngine.maxYear) {
      return;
    }
    final day =
        selected.day
            .clamp(1, SolarDate.daysInMonth(targetYear, targetMonth))
            .toInt();
    ref.read(selectedDateProvider.notifier).state = SolarDate(
      year: targetYear,
      month: targetMonth,
      day: day,
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
