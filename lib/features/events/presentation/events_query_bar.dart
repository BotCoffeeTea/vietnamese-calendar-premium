import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/calendar_event_filter.dart';
import '../domain/event_list_query.dart';
import '../domain/event_list_sort.dart';
import '../domain/event_models.dart';
import 'events_query_controller.dart';

/// Thanh lọc và sắp xếp sự kiện trong tab Sự kiện.
class EventsQueryBar extends ConsumerWidget {
  const EventsQueryBar({super.key, required this.matchingCount});

  /// Số sự kiện khớp bộ lọc trong danh sách đang xem (Sắp tới/Tất cả).
  final int matchingCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final query =
        ref.watch(eventsQueryProvider).valueOrNull ?? EventListQuery.defaults;
    final controller = ref.read(eventsQueryProvider.notifier);

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.filter_alt_outlined, size: 20, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bộ lọc & sắp xếp',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (query.hasActiveFilter)
                TextButton.icon(
                  onPressed: controller.clearFilter,
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('Xóa lọc'),
                ),
            ],
          ),
          Text(
            query.hasActiveFilter
                ? 'Đang lọc: $matchingCount sự kiện'
                : 'Tổng: $matchingCount sự kiện',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Sắp xếp',
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<EventListSort>(
              showSelectedIcon: false,
              segments: <ButtonSegment<EventListSort>>[
                for (final sort in EventListSort.values)
                  ButtonSegment<EventListSort>(
                    value: sort,
                    label: Text(sort.label),
                  ),
              ],
              selected: <EventListSort>{query.sort},
              onSelectionChanged: (values) {
                controller.setSort(values.first);
              },
            ),
          ),
          const SizedBox(height: 10),
          _FilterChipGroup(
            label: 'Loại',
            children: <Widget>[
              for (final type in CalendarEventTypeFilter.values)
                _chip(
                  label: type.label,
                  selected: query.filter.types.contains(type),
                  onSelected: () => controller.toggleType(type),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _FilterChipGroup(
            label: 'Nguồn',
            children: <Widget>[
              for (final source in CalendarEventSourceFilter.values)
                _chip(
                  label: source.label,
                  selected: query.filter.sources.contains(source),
                  onSelected: () => controller.toggleSource(source),
                ),
            ],
          ),
          const SizedBox(height: 8),
          _FilterChipGroup(
            label: 'Nhóm',
            children: <Widget>[
              for (final category in EventCategory.values)
                _chip(
                  label: category.label,
                  selected: query.filter.categories.contains(category),
                  onSelected: () => controller.toggleCategory(category),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required VoidCallback onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

class _FilterChipGroup extends StatelessWidget {
  const _FilterChipGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: children),
      ],
    );
  }
}
