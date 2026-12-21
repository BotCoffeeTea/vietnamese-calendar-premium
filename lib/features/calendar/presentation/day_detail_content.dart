import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/almanac.dart';
import '../domain/can_chi.dart';
import '../domain/holidays.dart';
import '../domain/lunar_date.dart';
import '../domain/solar_date.dart';
import '../domain/solar_terms.dart';
import '../domain/vietnam_calendar_engine.dart';
import '../../events/domain/event_models.dart';
import '../../events/domain/event_occurrence.dart';

class DayDetailContent extends ConsumerWidget {
  const DayDetailContent({
    super.key,
    required this.date,
    this.onAddEvent,
    this.onEditEvent,
  });

  final SolarDate date;
  final VoidCallback? onAddEvent;
  final ValueChanged<AppEvent>? onEditEvent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final almanac = VietnamCalendarEngine.almanacFor(date);
    final termOnDate = VietnamCalendarEngine.solarTermOnDate(date);
    final nextTerm = VietnamCalendarEngine.nextSolarTerm(date);
    final holidays = VietnamHolidays.holidaysOn(date);
    final occurrences = ref.watch(occurrencesOnDateProvider(date));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _HeroDateCard(date: date, lunar: lunar, almanac: almanac),
        const SizedBox(height: 18),
        _CanChiCard(almanac: almanac),
        const SizedBox(height: 18),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(
                title: 'Lịch vạn niên',
                subtitle: 'Thông tin tham khảo theo lệ truyền thống',
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _InfoTile(
                      label: 'Trực ngày',
                      value: almanac.truc.name,
                      icon: Icons.auto_awesome_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InfoTile(
                      label: 'Ngày tốt/xấu',
                      value: almanac.truc.isGood ? 'Ngày tốt' : 'Ngày xấu',
                      icon: almanac.truc.isGood
                          ? Icons.thumb_up_alt_outlined
                          : Icons.warning_amber_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                almanac.truc.summary,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final task in almanac.truc.goodFor)
                    _SoftChip(
                      label: 'Nên: $task',
                      color: scheme.primaryContainer,
                      foreground: scheme.onPrimaryContainer,
                    ),
                  for (final task in almanac.truc.avoid)
                    _SoftChip(
                      label: 'Kiêng: $task',
                      color: scheme.errorContainer,
                      foreground: scheme.onErrorContainer,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Giờ hoàng đạo',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final hour in almanac.auspiciousHours)
                    _SoftChip(
                      label: '${hour.branchName} • ${hour.timeRange}',
                      color: scheme.secondaryContainer,
                      foreground: scheme.onSecondaryContainer,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Hướng xuất hành',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _InfoTile(
                      label: almanac.hyThan.name,
                      value: almanac.hyThan.direction,
                      icon: Icons.explore_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InfoTile(
                      label: almanac.taiThan.name,
                      value: almanac.taiThan.direction,
                      icon: Icons.savings_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                almanac.disclaimer,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle(
                title: 'Tiết khí',
                subtitle: 'Tính theo kinh độ mặt trời, giờ Việt Nam',
              ),
              const SizedBox(height: 12),
              if (termOnDate != null)
                _InfoTile(
                  label: 'Hôm nay là tiết khí',
                  value: termOnDate.label,
                  icon: Icons.eco_outlined,
                )
              else if (nextTerm != null)
                _InfoTile(
                  label: 'Tiết khí tới',
                  value: '${nextTerm.label} • ${nextTerm.date.display}',
                  icon: Icons.eco_outlined,
                )
              else
                Text(
                  'Không có dữ liệu tiết khí trong phạm vi hỗ trợ.',
                  style: theme.textTheme.bodyMedium,
                ),
              if (termOnDate != null) ...[
                const SizedBox(height: 8),
                Text(
                  termOnDate.term.isMajor ? 'Trung khí' : 'Tiết khí',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (holidays.isNotEmpty) ...[
          const SizedBox(height: 18),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle(
                  title: 'Ngày lễ, ngày kỷ niệm',
                  subtitle: 'Phân biệt ngày nghỉ chính thức và ngày truyền thống',
                ),
                const SizedBox(height: 10),
                for (final holiday in holidays)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                holiday.name,
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            if (holiday.isOfficialDayOff)
                              _SoftChip(
                                label: 'Ngày nghỉ chính thức',
                                color: scheme.primaryContainer,
                                foreground: scheme.onPrimaryContainer,
                              )
                            else
                              _SoftChip(
                                label: holiday.kind == HolidayKind.traditional
                                    ? 'Truyền thống'
                                    : 'Kỷ niệm',
                                color: scheme.secondaryContainer,
                                foreground: scheme.onSecondaryContainer,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          holiday.description,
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
        ],
        const SizedBox(height: 18),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(
                title: 'Sự kiện trong ngày',
                subtitle: 'Sinh nhật, ngày giỗ, kỷ niệm và nhắc việc',
                trailing: TextButton.icon(
                  onPressed: onAddEvent,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Thêm'),
                ),
              ),
              const SizedBox(height: 8),
              occurrences.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => Text(
                  'Không tải được sự kiện: $error',
                  style: theme.textTheme.bodySmall,
                ),
                data: (items) {
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Chưa có sự kiện nào trong ngày này.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final occurrence in items)
                        _EventRow(
                          occurrence: occurrence,
                          onTap: onEditEvent == null
                              ? null
                              : () => onEditEvent!(occurrence.event),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Dữ liệu lịch âm được tính offline bằng Calendar Engine nội bộ. '
          'Với mốc lịch sử hoặc pháp lý quan trọng, nên đối chiếu thêm lịch '
          'công bố chính thức.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _HeroDateCard extends StatelessWidget {
  const _HeroDateCard({
    required this.date,
    required this.lunar,
    required this.almanac,
  });

  final SolarDate date;
  final LunarDate lunar;
  final AlmanacInfo almanac;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onHero = scheme.onPrimary;
    final yearCanChi = almanac.yearCanChi.name;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, AppColors.jadeBright, 0.72) ??
                AppColors.jadeBright,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  VietnamCalendarEngine.weekdayLabel(date.weekday),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: onHero.withValues(alpha: 0.9),
                  ),
                ),
              ),
              _HeroPill(
                label: 'Năm $yearCanChi',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${date.day}',
                style: theme.textTheme.displaySmall?.copyWith(
                  color: onHero,
                  fontSize: 64,
                  height: 0.95,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 14),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tháng ${date.month}, ${date.year}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: onHero,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Dương lịch',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onHero.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: onHero.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Âm lịch',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: onHero.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${lunar.day} ${VietnamCalendarEngine.lunarMonthDisplay(lunar.month, isLeap: lunar.isLeap)} năm ${lunar.year}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ngày ${almanac.dayCanChi.name} • Tháng ${almanac.monthCanChiLabel}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: onHero.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onHero = theme.colorScheme.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: onHero.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: onHero,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CanChiCard extends StatelessWidget {
  const _CanChiCard({required this.almanac});

  final AlmanacInfo almanac;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
            title: 'Can Chi',
            subtitle: 'Ngày, tháng và năm theo lịch âm',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InfoTile(
                  label: 'Ngày',
                  value: almanac.dayCanChi.name,
                  icon: Icons.today_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoTile(
                  label: 'Tháng',
                  value: almanac.monthCanChiLabel,
                  icon: Icons.calendar_view_month_outlined,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _InfoTile(
                  label: 'Năm',
                  value: almanac.yearCanChi.name,
                  icon: Icons.year_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Can Chi được tính theo quy tắc truyền thống; tên tháng nhuận lấy '
            'theo tháng trước kèm chữ “nhuận”.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = color ?? scheme.surfaceContainerHighest;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SoftChip extends StatelessWidget {
  const _SoftChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

class _EventRow extends StatelessWidget {
  const _EventRow({required this.occurrence, this.onTap});

  final EventOccurrence occurrence;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = occurrence.event;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.event_available_rounded,
          color: theme.colorScheme.onPrimaryContainer,
        ),
      ),
      title: Text(event.title),
      subtitle: Text(
        '${event.kind.label} • ${event.category.label}'
        '${event.repeatYearly ? ' • Lặp hằng năm' : ''}',
      ),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded),
    );
  }
}
