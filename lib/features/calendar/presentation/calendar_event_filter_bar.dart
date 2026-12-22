import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/surface_card.dart';
import '../../events/domain/event_models.dart';
import '../domain/calendar_event_filter.dart';
import 'calendar_event_filter_controller.dart';

/// Thanh lọc sự kiện trong tab Lịch: lọc theo loại, nguồn và nhóm, hiển thị số
/// lượng khớp bộ lọc và nút xóa lọc.
class CalendarEventFilterBar extends ConsumerWidget {
  const CalendarEventFilterBar({super.key, required this.matchingCount});

  /// Số lần xuất hiện khớp bộ lọc trong phạm vi đang xem.
  final int matchingCount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final filter =
        ref.watch(calendarEventFilterProvider).valueOrNull ??
        CalendarEventFilter.none;
    final controller = ref.read(calendarEventFilterProvider.notifier);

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
                  'Bộ lọc sự kiện',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (filter.isActive)
                TextButton.icon(
                  onPressed: controller.clear,
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('Xóa lọc'),
                ),
            ],
          ),
          Text(
            filter.isActive
                ? 'Đang lọc: $matchingCount sự kiện'
                : 'Tổng: $matchingCount sự kiện',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          _FilterChipGroup(
            label: 'Loại',
            children: <Widget>[
              for (final type in CalendarEventTypeFilter.values)
                _chip(
                  label: type.label,
                  selected: filter.types.contains(type),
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
                  selected: filter.sources.contains(source),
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
                  selected: filter.categories.contains(category),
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
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
