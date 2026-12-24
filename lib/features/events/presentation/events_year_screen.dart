import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../domain/event_models.dart';
import '../domain/event_occurrence.dart';
import '../domain/event_year_overview.dart';
import 'event_editor_screen.dart';

/// Màn hình “Sự kiện trong năm”: các lần xuất hiện theo tháng dương 1800–2199.
class EventsYearScreen extends ConsumerStatefulWidget {
  const EventsYearScreen({super.key, this.initialYear});

  final int? initialYear;

  @override
  ConsumerState<EventsYearScreen> createState() => _EventsYearScreenState();
}

class _EventsYearScreenState extends ConsumerState<EventsYearScreen> {
  late int _year;

  @override
  void initState() {
    super.initState();
    _year = _resolveInitialYear();
  }

  int _resolveInitialYear() {
    final requested = widget.initialYear;
    if (requested != null) {
      return requested
          .clamp(EventYearOverview.minYear, EventYearOverview.maxYear)
          .toInt();
    }
    final today = SolarDate.fromDateTime(DateTime.now());
    return today.year
        .clamp(EventYearOverview.minYear, EventYearOverview.maxYear)
        .toInt();
  }

  void _shiftYear(int delta) {
    final next = _year + delta;
    if (next < EventYearOverview.minYear || next > EventYearOverview.maxYear) {
      return;
    }
    setState(() => _year = next);
  }

  Future<void> _openEditor(AppEvent event, SolarDate date) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EventEditorScreen(event: event, initialDate: date),
      ),
    );
    if (result == true) {
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final eventsAsync = ref.watch(eventsProvider);
    final canGoPrev = _year > EventYearOverview.minYear;
    final canGoNext = _year < EventYearOverview.maxYear;
    final noteStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Sự kiện trong năm',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: eventsAsync.when(
          loading: () => const LoadingView(),
          error:
              (error, _) => ErrorView(
                message: 'Không tải được sự kiện: $error',
                onRetry: () => ref.invalidate(eventsProvider),
              ),
          data: (events) {
            final months = EventYearOverview.monthsFor(events, _year);
            var total = 0;
            for (final group in months) {
              total += group.occurrences.length;
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Năm trước',
                      onPressed: canGoPrev ? () => _shiftYear(-1) : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'Năm $_year',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            'Sự kiện theo dương lịch',
                            textAlign: TextAlign.center,
                            style: noteStyle,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Năm sau',
                      onPressed: canGoNext ? () => _shiftYear(1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Sự kiện được tính offline từ dữ liệu trên thiết bị theo '
                  'ngày dương, ngày âm và quy tắc lặp lại đã đặt. Chạm vào '
                  'sự kiện để sửa.',
                  textAlign: TextAlign.center,
                  style: noteStyle,
                ),
                const SizedBox(height: 12),
                if (months.isEmpty)
                  EmptyState(
                    icon: Icons.event_busy_rounded,
                    title: 'Không có sự kiện trong năm $_year',
                    message:
                        'Chưa có sự kiện nào diễn ra trong năm $_year. '
                        'Thêm sự kiện trong tab Sự kiện để ứng dụng nhắc '
                        'bạn đúng ngày.',
                  )
                else ...[
                  Text(
                    'Tổng: $total sự kiện trong năm $_year',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final group in months) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
                      child: Text(
                        group.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (final occurrence in group.occurrences) ...[
                      _EventYearRow(
                        occurrence: occurrence,
                        onTap:
                            () =>
                                _openEditor(occurrence.event, occurrence.date),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 4),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EventYearRow extends StatelessWidget {
  const _EventYearRow({required this.occurrence, required this.onTap});

  final EventOccurrence occurrence;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final event = occurrence.event;
    final date = occurrence.date;
    final lunar = occurrence.lunarDate;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      semanticLabel:
          '${event.title}, ${date.display}, âm lịch ${lunar.display}; '
          'sửa sự kiện',
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 54,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${date.day}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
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
                Text(event.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  '${VietnamCalendarEngine.weekdayLabel(date.weekday)}, '
                  '${date.display}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Âm lịch: ${lunar.display}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${event.kind.label} • ${event.category.label}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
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
