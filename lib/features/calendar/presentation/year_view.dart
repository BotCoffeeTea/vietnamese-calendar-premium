import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/calendar_view_mode.dart';
import '../domain/can_chi.dart';
import '../domain/lunar_date.dart';
import '../domain/solar_date.dart';
import '../domain/vietnam_calendar_engine.dart';
import 'lunar_year_screen.dart';

class YearView extends ConsumerWidget {
  const YearView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = ref.watch(selectedDateProvider);
    final year = selected.year;

    final lunarYear = year;
    final yearCanChi = CanChi.forLunarYear(lunarYear).name;
    final months = VietnamCalendarEngine.monthsInLunarYear(lunarYear);
    final leapMonths = months.where((moon) => moon.isLeap).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Năm trước',
              onPressed: () => _shiftYear(ref, selected, -1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    'Năm $year',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                  Text(
                    'Năm âm ${CanChi.forLunarYear(lunarYear).name}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Năm sau',
              onPressed: () => _shiftYear(ref, selected, 1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.auto_awesome_outlined,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Năm $yearCanChi', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      leapMonths.isEmpty
                          ? 'Năm âm không có tháng nhuận.'
                          : 'Năm âm có tháng ${leapMonths.first.month} nhuận.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () {
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => LunarYearScreen(initialLunarYear: lunarYear),
              ),
            );
          },
          icon: const Icon(Icons.bedtime_outlined),
          label: const Text('Xem lịch âm năm'),
        ),
        const SizedBox(height: 12),
        for (var month = 1; month <= 12; month++) ...[
          _MonthSummaryCard(
            year: year,
            month: month,
            onTap: () {
              ref.read(selectedDateProvider.notifier).state = SolarDate(
                year: year,
                month: month,
                day: 1,
              );
              ref.read(calendarViewModeProvider.notifier).state =
                  CalendarViewMode.month;
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  void _shiftYear(WidgetRef ref, SolarDate selected, int delta) {
    final targetYear = selected.year + delta;
    if (targetYear < VietnamCalendarEngine.minYear ||
        targetYear > VietnamCalendarEngine.maxYear) {
      return;
    }
    final day =
        selected.day
            .clamp(1, SolarDate.daysInMonth(targetYear, selected.month))
            .toInt();
    ref.read(selectedDateProvider.notifier).state = SolarDate(
      year: targetYear,
      month: selected.month,
      day: day,
    );
  }
}

class _MonthSummaryCard extends StatelessWidget {
  const _MonthSummaryCard({
    required this.year,
    required this.month,
    required this.onTap,
  });

  final int year;
  final int month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final firstDay = SolarDate(year: year, month: month, day: 1);
    final lastDay = SolarDate(
      year: year,
      month: month,
      day: SolarDate.daysInMonth(year, month),
    );
    final firstLunar = VietnamCalendarEngine.solarToLunar(firstDay);
    final lastLunar = VietnamCalendarEngine.solarToLunar(lastDay);

    final sameLunarMonth =
        firstLunar.year == lastLunar.year &&
        firstLunar.month == lastLunar.month &&
        firstLunar.isLeap == lastLunar.isLeap;
    final lunarRange =
        sameLunarMonth
            ? 'Tháng ${firstLunar.month}${firstLunar.isLeap ? ' nhuận' : ''} âm'
            : '${_shortLunar(firstLunar)} → ${_shortLunar(lastLunar)}';

    return SurfaceCard(
      onTap: onTap,
      semanticLabel:
          'Tháng $month/$year, $lunarRange, '
          '${SolarDate.daysInMonth(year, month)} ngày dương',
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${month.toString().padLeft(2, '0')}',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tháng $month/$year', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  '$lunarRange • ${SolarDate.daysInMonth(year, month)} ngày dương',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }

  String _shortLunar(LunarDate lunar) {
    return '${lunar.day}/${lunar.month}${lunar.isLeap ? 'N' : ''}/${lunar.year}';
  }
}
