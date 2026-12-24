import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/domain/event_models.dart';
import '../../events/domain/event_occurrence.dart';
import '../../events/presentation/event_editor_screen.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../weather/presentation/weather_screen.dart';
import '../domain/calendar_event_filter.dart';
import '../domain/calendar_view_mode.dart';
import '../domain/holidays.dart';
import '../domain/solar_date.dart';
import '../domain/vietnam_calendar_engine.dart';
import 'calendar_event_filter_bar.dart';
import 'calendar_event_filter_controller.dart';
import 'day_detail_content.dart';
import 'day_detail_screen.dart';
import 'month_view.dart';
import 'today_overview_screen.dart';
import 'week_view.dart';
import 'year_view.dart';

class CalendarScreen extends ConsumerWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final selected = ref.watch(selectedDateProvider);
    final viewMode = ref.watch(calendarViewModeProvider);
    final filter =
        ref.watch(calendarEventFilterProvider).valueOrNull ??
        CalendarEventFilter.none;
    final events = ref.watch(eventsProvider).valueOrNull ?? const <AppEvent>[];
    final range = _visibleRange(selected, viewMode);
    final matchingCount = countFilteredOccurrences(
      events: events,
      filter: filter,
      start: range.start,
      end: range.end,
    );

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Lịch Việt Nam',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            Text('Vạn niên', style: theme.textTheme.titleLarge),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Tổng quan hôm nay',
            onPressed: () {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => const TodayOverviewScreen(),
                ),
              );
            },
            icon: const Icon(Icons.auto_awesome_outlined),
          ),
          IconButton(
            tooltip: 'Về hôm nay',
            onPressed: () {
              ref
                  .read(selectedDateProvider.notifier)
                  .state = SolarDate.fromDateTime(DateTime.now());
              ref.read(calendarViewModeProvider.notifier).state =
                  CalendarViewMode.month;
            },
            icon: const Icon(Icons.today_outlined),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 36),
          children: [
            _CalendarIntro(date: selected),
            const SizedBox(height: 14),
            const _ViewModeSelector(),
            const SizedBox(height: 12),
            if (viewMode == CalendarViewMode.day)
              DayDetailContent(
                date: selected,
                onAddEvent: () => _openEditor(context, ref, selected),
                onEditEvent:
                    (event) =>
                        _openEditor(context, ref, selected, existing: event),
              )
            else ...[
              if (viewMode == CalendarViewMode.month)
                const MonthView()
              else if (viewMode == CalendarViewMode.week)
                const WeekView()
              else
                const YearView(),
              const SizedBox(height: 12),
              _SelectedDaySummary(date: selected),
              const SizedBox(height: 14),
              CalendarEventFilterBar(matchingCount: matchingCount),
              const SizedBox(height: 14),
              const _UpcomingPreview(),
            ],
            const SizedBox(height: 12),
            const _WeatherStrip(),
            const SizedBox(height: 8),
            Text(
              'Lịch âm, Can Chi và lịch vạn niên được tính offline. '
              'Thông tin tín ngưỡng chỉ mang tính tham khảo.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    WidgetRef ref,
    SolarDate initialDate, {
    AppEvent? existing,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder:
            (_) => EventEditorScreen(event: existing, initialDate: initialDate),
      ),
    );
    if (result == true) {
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
    }
  }

  _CalendarRange _visibleRange(SolarDate selected, CalendarViewMode mode) {
    switch (mode) {
      case CalendarViewMode.day:
        return _CalendarRange(selected, selected);
      case CalendarViewMode.week:
        final days = VietnamCalendarEngine.weekContaining(selected);
        return _CalendarRange(days.first, days.last);
      case CalendarViewMode.month:
        final firstDay = SolarDate(
          year: selected.year,
          month: selected.month,
          day: 1,
        );
        final dayCount = SolarDate.daysInMonth(selected.year, selected.month);
        final leading = firstDay.weekday - 1;
        final totalCells = ((leading + dayCount + 6) ~/ 7) * 7;
        final firstCell = firstDay.addDays(-leading);
        return _CalendarRange(firstCell, firstCell.addDays(totalCells - 1));
      case CalendarViewMode.year:
        return _CalendarRange(
          SolarDate(year: selected.year, month: 1, day: 1),
          SolarDate(year: selected.year, month: 12, day: 31),
        );
    }
  }
}

class _CalendarIntro extends StatelessWidget {
  const _CalendarIntro({required this.date});

  final SolarDate date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final today = SolarDate.fromDateTime(DateTime.now()) == date;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  today ? 'Hôm nay' : 'Ngày đang chọn',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${VietnamCalendarEngine.weekdayLabel(date.weekday)}, ${date.display}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Âm lịch ${lunar.day} tháng ${lunar.month}${lunar.isLeap ? ' nhuận' : ''} năm ${lunar.year}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.wb_twilight_rounded,
              color: theme.colorScheme.onPrimaryContainer,
              size: 25,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarRange {
  const _CalendarRange(this.start, this.end);

  final SolarDate start;
  final SolarDate end;
}

class _ViewModeSelector extends ConsumerWidget {
  const _ViewModeSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(calendarViewModeProvider);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SegmentedButton<CalendarViewMode>(
        showSelectedIcon: false,
        segments: CalendarViewMode.values
            .map(
              (value) => ButtonSegment<CalendarViewMode>(
                value: value,
                label: Text(value.label),
              ),
            )
            .toList(growable: false),
        selected: <CalendarViewMode>{mode},
        onSelectionChanged: (values) {
          ref.read(calendarViewModeProvider.notifier).state = values.first;
        },
      ),
    );
  }
}

class _WeatherStrip extends ConsumerWidget {
  const _WeatherStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settingsAsync = ref.watch(settingsProvider);
    final settings = settingsAsync.valueOrNull ?? AppSettings.defaults;
    if (!settings.weatherEnabled) return const SizedBox.shrink();

    final weather = ref.watch(weatherProvider);
    return weather.when(
      loading:
          () => SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Đang tải thời tiết cho ${settings.weatherLocationName}…',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      error:
          (error, _) => SurfaceCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.cloud_off_outlined, color: scheme.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Thời tiết chưa khả dụng. Lịch và sự kiện vẫn hoạt động bình thường.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Thử lại',
                  onPressed: () => ref.invalidate(weatherProvider),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
      data: (data) {
        if (data == null) return const SizedBox.shrink();
        return SurfaceCard(
          padding: const EdgeInsets.all(16),
          semanticLabel:
              'Thời tiết ${data.locationName}, '
              '${data.current.temperatureC.round()} độ C, '
              '${data.current.description}; mở chi tiết thời tiết',
          onTap: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(builder: (_) => const WeatherScreen()),
            );
          },
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _weatherIcon(data.current.weatherCode),
                  color: scheme.onPrimaryContainer,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            data.locationName,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (data.isStale) _TinyStatus(label: 'Dữ liệu lưu'),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${data.current.temperatureC.round()}°C · '
                      '${data.current.description}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Cập nhật lúc ${_formatDateTime(data.fetchedAt)} '
                      '• Open-Meteo',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Làm mới thời tiết',
                onPressed: () => ref.invalidate(weatherProvider),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TinyStatus extends StatelessWidget {
  const _TinyStatus({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SelectedDaySummary extends ConsumerWidget {
  const _SelectedDaySummary({required this.date});

  final SolarDate date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final almanac = VietnamCalendarEngine.almanacFor(date);
    final holidays = VietnamHolidays.holidaysOn(date);
    final occurrences = ref.watch(occurrencesOnDateProvider(date));
    final filter =
        ref.watch(calendarEventFilterProvider).valueOrNull ??
        CalendarEventFilter.none;
    final eventCount =
        filter
            .filterOccurrences(
              occurrences.valueOrNull ?? const <EventOccurrence>[],
            )
            .length;

    return SurfaceCard(
      semanticLabel:
          'Xem chi tiết ngày ${date.display}, âm lịch ${lunar.display}',
      onTap: () {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => DayDetailScreen(date: date)),
        );
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 62,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${date.day}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'T${date.month}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimaryContainer,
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
                Text(
                  '${VietnamCalendarEngine.weekdayLabel(date.weekday)}, ${date.display}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Âm lịch: ${lunar.day} ${VietnamCalendarEngine.lunarMonthDisplay(lunar.month, isLeap: lunar.isLeap)} năm ${lunar.year}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _TinyStatus(label: 'Ngày ${almanac.dayCanChi.name}'),
                    _TinyStatus(label: 'Trực ${almanac.truc.name}'),
                    _TinyStatus(
                      label: almanac.truc.isGood ? 'Ngày tốt' : 'Ngày xấu',
                    ),
                  ],
                ),
                if (holidays.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    holidays.map((holiday) => holiday.name).join(' • '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (eventCount > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    '$eventCount sự kiện trong ngày',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

class _UpcomingPreview extends ConsumerWidget {
  const _UpcomingPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final upcoming = ref.watch(upcomingEventsProvider);
    final filter =
        ref.watch(calendarEventFilterProvider).valueOrNull ??
        CalendarEventFilter.none;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          title: 'Sự kiện sắp tới',
          subtitle: 'Sinh nhật, ngày giỗ, kỷ niệm và nhắc việc',
          trailing: TextButton.icon(
            onPressed: () {
              Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder:
                      (_) => EventEditorScreen(
                        initialDate: ref.read(selectedDateProvider),
                      ),
                ),
              );
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Thêm'),
          ),
        ),
        const SizedBox(height: 10),
        upcoming.when(
          loading:
              () => const Padding(
                padding: EdgeInsets.all(22),
                child: Center(child: CircularProgressIndicator()),
              ),
          error:
              (error, _) => SurfaceCard(
                child: Text(
                  'Không tải được sự kiện sắp tới：$error',
                  style: theme.textTheme.bodySmall,
                ),
              ),
          data: (items) {
            final visible = filter.filterOccurrences(items);
            if (visible.isEmpty) {
              return SurfaceCard(
                child: Row(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        filter.isActive
                            ? 'Không có sự kiện sắp tới khớp bộ lọc.'
                            : 'Chưa có sự kiện sắp tới. Thêm sinh nhật hoặc '
                                'ngày giỗ để không bỏ lỡ ngày quan trọng.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              );
            }
            final preview = visible.take(3).toList(growable: false);
            return Column(
              children: [
                for (final occurrence in preview) ...[
                  SurfaceCard(
                    semanticLabel:
                        'Sửa sự kiện ${occurrence.event.title}, '
                        '${occurrence.date.display}',
                    onTap: () async {
                      await Navigator.of(context).push<bool>(
                        MaterialPageRoute<bool>(
                          builder:
                              (_) => EventEditorScreen(event: occurrence.event),
                        ),
                      );
                    },
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${occurrence.date.day}',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color:
                                        theme.colorScheme.onSecondaryContainer,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'T${occurrence.date.month}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color:
                                        theme.colorScheme.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                occurrence.event.title,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${occurrence.event.kind.label} • Âm lịch '
                                '${occurrence.lunarDate.shortDisplay}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

IconData _weatherIcon(int code) {
  if (code == 0) return Icons.wb_sunny_outlined;
  if (code <= 3) return Icons.cloud_outlined;
  if (code == 45 || code == 48) return Icons.cloud_queue_rounded;
  if (code >= 51 && code <= 57) return Icons.grain_rounded;
  if (code >= 61 && code <= 67) return Icons.water_drop_outlined;
  if (code >= 71 && code <= 77) return Icons.ac_unit_rounded;
  if (code >= 80 && code <= 82) return Icons.cloud_outlined;
  if (code >= 95) return Icons.bolt_rounded;
  return Icons.cloud_queue_rounded;
}

String _formatDateTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$hour:$minute $day/$month';
}
