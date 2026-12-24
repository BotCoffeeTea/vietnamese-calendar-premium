import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/calendar_view_mode.dart';
import '../domain/can_chi.dart';
import '../domain/lunar_year_overview.dart';
import '../domain/solar_date.dart';
import '../domain/vietnam_calendar_engine.dart';

/// Màn hình “Lịch âm năm”: duyệt các tháng âm của một năm âm 1800–2199.
class LunarYearScreen extends ConsumerStatefulWidget {
  const LunarYearScreen({super.key, this.initialLunarYear});

  final int? initialLunarYear;

  @override
  ConsumerState<LunarYearScreen> createState() => _LunarYearScreenState();
}

class _LunarYearScreenState extends ConsumerState<LunarYearScreen> {
  late int _lunarYear;

  @override
  void initState() {
    super.initState();
    _lunarYear = _resolveInitialYear();
  }

  int _resolveInitialYear() {
    final requested = widget.initialLunarYear;
    if (requested != null) {
      return requested
          .clamp(LunarYearOverview.minYear, LunarYearOverview.maxYear)
          .toInt();
    }
    final selected = ref.read(selectedDateProvider);
    final today = SolarDate.fromDateTime(DateTime.now());
    final date =
        VietnamCalendarEngine.isSupportedSolarDate(selected) ? selected : today;
    final lunarYear = VietnamCalendarEngine.solarToLunar(date).year;
    return lunarYear
        .clamp(LunarYearOverview.minYear, LunarYearOverview.maxYear)
        .toInt();
  }

  void _shiftYear(int delta) {
    final next = _lunarYear + delta;
    if (next < LunarYearOverview.minYear || next > LunarYearOverview.maxYear) {
      return;
    }
    setState(() => _lunarYear = next);
  }

  void _openMonth(LunarYearMonth month) {
    ref.read(selectedDateProvider.notifier).state = month.start;
    ref.read(calendarViewModeProvider.notifier).state = CalendarViewMode.month;
    ref.read(appTabIndexProvider.notifier).state = 0;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final months = LunarYearOverview.monthsFor(_lunarYear);
    final canGoPrev = _lunarYear > LunarYearOverview.minYear;
    final canGoNext = _lunarYear < LunarYearOverview.maxYear;
    final canChi = CanChi.forLunarYear(_lunarYear);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Lịch âm năm',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Năm âm trước',
                  onPressed: canGoPrev ? () => _shiftYear(-1) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'Năm âm $_lunarYear',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge,
                      ),
                      Text(
                        'Năm ${canChi.name}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Năm âm sau',
                  onPressed: canGoNext ? () => _shiftYear(1) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Chạm vào tháng để mở tab Lịch ở chế độ tháng tại ngày mùng 1. '
              'Toàn bộ dữ liệu tính offline từ lịch âm và ngày lễ hiện có.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (final month in months) ...[
              _LunarMonthCard(month: month, onTap: () => _openMonth(month)),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _LunarMonthCard extends StatelessWidget {
  const _LunarMonthCard({required this.month, required this.onTap});

  final LunarYearMonth month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accentColor =
        month.isLeap ? scheme.secondaryContainer : scheme.primaryContainer;
    final accentForeground =
        month.isLeap ? scheme.onSecondaryContainer : scheme.onPrimaryContainer;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      onTap: onTap,
      semanticLabel:
          '${month.name}, dương lịch ${month.start.display} – '
          '${month.end.display}, ${month.days} ngày',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${month.month}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: accentForeground,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                ),
                if (month.isLeap)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'nhuận',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: accentForeground,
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
                Text(month.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Dương lịch: ${month.start.display} – ${month.end.display}'
                  ' • ${month.days} ngày',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final special in month.specialDays)
                      _SpecialDayChip(special: special),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.chevron_right_rounded,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpecialDayChip extends StatelessWidget {
  const _SpecialDayChip({required this.special});

  final LunarMonthSpecialDay special;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background =
        special.isFestival
            ? scheme.primaryContainer
            : scheme.secondaryContainer;
    final foreground =
        special.isFestival
            ? scheme.onPrimaryContainer
            : scheme.onSecondaryContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        special.label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
