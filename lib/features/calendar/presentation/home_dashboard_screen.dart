import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/presentation/events_screen.dart';
import '../../prayer_library/presentation/prayer_list_screen.dart';
import '../../utilities/presentation/utilities_screen.dart';
import '../domain/solar_date.dart';
import '../domain/vietnam_calendar_engine.dart';
import '../domain/almanac.dart';

class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = ref.watch(selectedDateProvider);
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final almanac = VietnamCalendarEngine.almanacFor(date);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final today = SolarDate.fromDateTime(DateTime.now());
    final upcoming = ref.watch(upcomingEventsProvider);
    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.nights_stay_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lịch Việt Nam',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.15,
                        ),
                      ),
                      Text(
                        'Tinh hoa lịch Việt',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Chọn ngày',
                  onPressed: () => _chooseDate(context, ref, date),
                  icon: const Icon(Icons.calendar_month_rounded),
                ),
                IconButton(
                  tooltip: 'Về hôm nay',
                  onPressed:
                      () =>
                          ref.read(selectedDateProvider.notifier).state = today,
                  icon: const Icon(Icons.today_rounded),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _LunarHero(
              date: date,
              lunarDay: lunar.day,
              lunarMonth: lunar.month,
              lunarYear: lunar.year,
              isLeap: lunar.isLeap,
              isToday: date == today,
              weekday: VietnamCalendarEngine.weekdayLabel(date.weekday),
            ),
            const SizedBox(height: 14),
            _DayFortuneCard(almanac: almanac),
            const SizedBox(height: 24),
            _Heading(
              title: 'Khám phá lịch',
              subtitle: 'Những thông tin quan trọng trong ngày',
              action: 'Mở lịch',
              onAction: () => ref.read(appTabIndexProvider.notifier).state = 1,
            ),
            const SizedBox(height: 12),
            _QuickInfoGrid(almanac: almanac),
            const SizedBox(height: 24),
            _Heading(
              title: 'Không bỏ lỡ',
              subtitle: 'Sự kiện và ngày đáng nhớ sắp tới',
              action: 'Sự kiện',
              onAction:
                  () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => const EventsScreen(),
                    ),
                  ),
            ),
            const SizedBox(height: 12),
            upcoming.when(
              loading:
                  () => const SurfaceCard(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: LinearProgressIndicator(),
                    ),
                  ),
              error:
                  (_, __) => const SurfaceCard(
                    child: ListTile(
                      leading: Icon(Icons.event_busy_outlined),
                      title: Text('Chưa tải được sự kiện'),
                      subtitle: Text(
                        'Lịch cá nhân vẫn được lưu trên thiết bị.',
                      ),
                    ),
                  ),
              data: (items) {
                if (items.isEmpty)
                  return SurfaceCard(
                    child: ListTile(
                      leading: Icon(
                        Icons.event_available_outlined,
                        color: colors.primary,
                      ),
                      title: const Text('Ngày của bạn, do bạn tạo nên'),
                      subtitle: const Text(
                        'Thêm sinh nhật, ngày giỗ và những dịp quan trọng.',
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                      ),
                      onTap:
                          () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => const EventsScreen(),
                            ),
                          ),
                    ),
                  );
                return Column(
                  children: [
                    for (final item in items.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SurfaceCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 2,
                            ),
                            leading: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: colors.secondaryContainer,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                Icons.event_note_rounded,
                                color: colors.onSecondaryContainer,
                              ),
                            ),
                            title: Text(
                              item.event.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            subtitle: Text(item.date.display),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap:
                                () => Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const EventsScreen(),
                                  ),
                                ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            _Heading(
              title: 'Văn hóa & tiện ích',
              subtitle: 'Tri thức truyền thống trong tầm tay',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _FeatureTile(
                    icon: Icons.menu_book_rounded,
                    title: 'Văn khấn',
                    subtitle: 'Nghi lễ Việt',
                    onTap:
                        () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const PrayerListScreen(),
                          ),
                        ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _FeatureTile(
                    icon: Icons.auto_awesome_rounded,
                    title: 'Tiện ích',
                    subtitle: 'Ngày tốt, Can Chi',
                    onTap:
                        () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const UtilitiesScreen(),
                          ),
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Center(
              child: Text(
                'LỊCH VIỆT NAM  •  VẠN NIÊN  •  BẢN SẮC VIỆT',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseDate(
    BuildContext context,
    WidgetRef ref,
    SolarDate date,
  ) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: date.toDateTime(),
      firstDate: DateTime(1800),
      lastDate: DateTime(2199, 12, 31),
      helpText: 'Chọn ngày cần tra cứu',
    );
    if (selected != null) {
      ref.read(selectedDateProvider.notifier).state = SolarDate.fromDateTime(
        selected,
      );
    }
  }
}

class _LunarHero extends StatelessWidget {
  const _LunarHero({
    required this.date,
    required this.lunarDay,
    required this.lunarMonth,
    required this.lunarYear,
    required this.isLeap,
    required this.isToday,
    required this.weekday,
  });
  final SolarDate date;
  final int lunarDay, lunarMonth, lunarYear;
  final bool isLeap, isToday;
  final String weekday;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF183D39), Color(0xFF285B50), Color(0xFF17342F)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isToday ? 'HÔM NAY' : 'NGÀY ĐANG XEM',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: const Color(0xFFD9C49A),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              const Icon(
                Icons.wb_twilight_rounded,
                color: Color(0xFFD9C49A),
                size: 24,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '$lunarDay',
            style: theme.textTheme.displayLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              height: .98,
              fontSize: 76,
              letterSpacing: -3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tháng $lunarMonth' +
                (isLeap ? ' nhuận' : '') +
                ' • Năm $lunarYear',
            style: theme.textTheme.titleMedium?.copyWith(
              color: const Color(0xFFF1E7D5),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: Colors.white.withValues(alpha: .18)),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                color: Color(0xFFD9C49A),
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  weekday + ', ' + date.display,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'DƯƠNG LỊCH',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: const Color(0xFFB9D0C5),
                  letterSpacing: .8,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayFortuneCard extends StatelessWidget {
  const _DayFortuneCard({required this.almanac});
  final AlmanacInfo almanac;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final good = almanac.truc.isGood;
    final color = good ? const Color(0xFF2E765A) : const Color(0xFF9B5547);
    return SurfaceCard(
      padding: const EdgeInsets.all(17),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              good
                  ? Icons.check_circle_outline_rounded
                  : Icons.info_outline_rounded,
              color: color,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  almanac.dayQualityLabel,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Trực ' + almanac.truc.name + ' · ' + almanac.truc.summary,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                ),
                const SizedBox(height: 7),
                Text(
                  'Can Chi ngày: ' + almanac.dayCanChi.name,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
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

class _QuickInfoGrid extends StatelessWidget {
  const _QuickInfoGrid({required this.almanac});
  final AlmanacInfo almanac;
  @override
  Widget build(BuildContext context) {
    final hours = almanac.auspiciousHours
        .take(3)
        .map((hour) => hour.timeRange)
        .join(' · ');
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _InfoTile(
                icon: Icons.schedule_rounded,
                label: 'Giờ hoàng đạo',
                value: hours.isEmpty ? 'Đang cập nhật' : hours,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _InfoTile(
                icon: Icons.explore_outlined,
                label: 'Hỷ thần',
                value: almanac.hyThan.direction,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _InfoTile(
                icon: Icons.savings_outlined,
                label: 'Tài thần',
                value: almanac.taiThan.direction,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _InfoTile(
                icon: Icons.calendar_view_month_rounded,
                label: 'Can Chi năm',
                value: almanac.yearCanChi.name,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 20),
          const SizedBox(height: 10),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({
    required this.title,
    required this.subtitle,
    this.action,
    this.onAction,
  });
  final String title, subtitle;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 24),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
