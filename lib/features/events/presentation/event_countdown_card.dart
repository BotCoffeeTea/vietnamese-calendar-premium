import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/solar_date.dart';
import '../domain/event_countdown.dart';
import '../domain/event_models.dart';

/// Thẻ đếm ngược tới các sự kiện, giỗ hoặc sinh nhật sắp tới.
///
/// Dữ liệu lấy từ [eventsProvider] và [EventRecurrence] hiện có; không sửa
/// dữ liệu, không đồng bộ và không phụ thuộc mạng.
class EventCountdownCard extends ConsumerWidget {
  const EventCountdownCard({super.key, this.today});

  /// Ngày hôm nay để tính đếm ngược; mặc định lấy ngày hiện tại của thiết bị.
  final SolarDate? today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final eventsAsync = ref.watch(eventsProvider);
    final day = today ?? SolarDate.fromDateTime(DateTime.now());

    return eventsAsync.when(
      loading:
          () => const SurfaceCard(
            padding: EdgeInsets.all(14),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                SizedBox(width: 12),
                Expanded(child: Text('Đang tính đếm ngược…')),
              ],
            ),
          ),
      error:
          (error, _) => SurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, color: scheme.error),
                const SizedBox(width: 12),
                const Expanded(child: Text('Không tải được ngày đếm ngược.')),
                IconButton(
                  tooltip: 'Thử lại',
                  onPressed: () => ref.invalidate(eventsProvider),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
      data: (events) {
        final countdowns = upcomingEventCountdowns(events, day);
        if (countdowns.isEmpty) {
          return SurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.hourglass_empty_rounded, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Chưa có ngày quan trọng sắp tới để đếm ngược.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return SurfaceCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.hourglass_bottom_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Đếm ngược ngày quan trọng',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              for (final countdown in countdowns) ...[
                const Divider(height: 20),
                _CountdownRow(countdown: countdown),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CountdownRow extends StatelessWidget {
  const _CountdownRow({required this.countdown});

  final EventCountdown countdown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final event = countdown.event;
    final isToday = countdown.daysRemaining == 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            _eventIcon(event.kind),
            color: scheme.onSecondaryContainer,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${event.kind.label} • ${countdown.date.display}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color:
                      isToday
                          ? scheme.primaryContainer
                          : scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  countdownDaysLabel(countdown.daysRemaining),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color:
                        isToday
                            ? scheme.onPrimaryContainer
                            : scheme.onSecondaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

IconData _eventIcon(EventKind kind) {
  switch (kind) {
    case EventKind.birthday:
      return Icons.cake_outlined;
    case EventKind.deathAnniversary:
      return Icons.local_florist_outlined;
    case EventKind.anniversary:
      return Icons.favorite_border_rounded;
    case EventKind.lunarEvent:
      return Icons.nightlight_outlined;
    case EventKind.solarEvent:
      return Icons.event_outlined;
    case EventKind.other:
      return Icons.event_available_outlined;
  }
}
