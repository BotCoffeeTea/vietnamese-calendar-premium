import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/domain/event_models.dart';
import '../../events/domain/event_occurrence.dart';
import '../../events/presentation/event_countdown_card.dart';
import '../../events/presentation/event_editor_screen.dart';
import '../../notes/domain/note_item.dart';
import '../../notes/presentation/notes_screen.dart';
import '../../prayer_library/domain/prayer_article.dart';
import '../../prayer_library/presentation/prayer_detail_screen.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../weather/domain/weather_models.dart';
import '../../weather/presentation/weather_screen.dart';
import '../domain/almanac.dart';
import '../domain/calendar_view_mode.dart';
import '../domain/solar_date.dart';
import '../domain/today_overview.dart';
import '../domain/vietnam_calendar_engine.dart';

/// Màn hình Tổng quan hôm nay: ngày âm dương, Can Chi, tiết khí, Trực, giờ
/// hoàng đạo gần nhất, hướng Tài/Hỷ Thần, sự kiện sắp tới, ghi chú gần đây,
/// văn khấn gợi ý và thời tiết hiện tại (nếu đã bật).
class TodayOverviewScreen extends ConsumerStatefulWidget {
  const TodayOverviewScreen({super.key});

  @override
  ConsumerState<TodayOverviewScreen> createState() =>
      _TodayOverviewScreenState();
}

class _TodayOverviewScreenState extends ConsumerState<TodayOverviewScreen> {
  DateTime _now = DateTime.now();

  void _refresh() {
    setState(() => _now = DateTime.now());
    ref.invalidate(upcomingEventsProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(occurrencesOnDateProvider);
    ref.invalidate(notesProvider);
    ref.invalidate(weatherProvider);
    ref.invalidate(prayerLibraryProvider);
  }

  void _goToCalendar() {
    ref.read(selectedDateProvider.notifier).state = SolarDate.fromDateTime(
      DateTime.now(),
    );
    ref.read(calendarViewModeProvider.notifier).state = CalendarViewMode.month;
    Navigator.of(context).maybePop();
  }

  Future<void> _openEventEditor(EventOccurrence occurrence) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => EventEditorScreen(event: occurrence.event),
      ),
    );
    if (!mounted) return;
    ref.invalidate(upcomingEventsProvider);
    ref.invalidate(eventsProvider);
    ref.invalidate(occurrencesOnDateProvider);
  }

  Future<void> _openNoteEditor(NoteItem note) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => NoteEditorScreen(note: note)),
    );
    if (!mounted) return;
    ref.invalidate(notesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? AppSettings.defaults;
    final prayerAsync = ref.watch(prayerLibraryProvider);
    final snapshot = TodayOverviewSnapshot.build(
      now: _now,
      prayers: prayerAsync.valueOrNull ?? const <PrayerArticle>[],
    );
    final upcoming = ref.watch(upcomingEventsProvider);
    final notes = ref.watch(notesProvider);
    final weather = ref.watch(weatherProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tổng quan hôm nay',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            _TodayHeroCard(snapshot: snapshot),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _MetricCard(
                    icon: Icons.schedule_rounded,
                    label: 'Giờ hoàng đạo gần nhất',
                    value: snapshot.auspiciousHourLabel ?? 'Không có dữ liệu',
                    color: scheme.primaryContainer,
                    foreground: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _DirectionsCard(almanac: snapshot.almanac)),
              ],
            ),
            if (settings.weatherEnabled) ...[
              const SizedBox(height: 14),
              _WeatherOverviewCard(
                weather: weather,
                onRetry: () => ref.invalidate(weatherProvider),
              ),
            ],
            const SizedBox(height: 14),
            EventCountdownCard(today: snapshot.date),
            const SizedBox(height: 20),
            const SectionTitle(
              title: 'Sự kiện sắp tới',
              subtitle: 'Sinh nhật, ngày giỗ, kỷ niệm và nhắc việc',
            ),
            const SizedBox(height: 10),
            upcoming.when(
              loading:
                  () => const SurfaceCard(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        SizedBox(width: 12),
                        Expanded(child: Text('Đang tải sự kiện sắp tới…')),
                      ],
                    ),
                  ),
              error:
                  (error, _) => _ErrorHint(
                    message: 'Không tải được sự kiện sắp tới.',
                    onRetry: () => ref.invalidate(upcomingEventsProvider),
                  ),
              data: (items) {
                if (items.isEmpty) {
                  return const _EmptyHint(
                    icon: Icons.event_available_outlined,
                    message:
                        'Chưa có sự kiện sắp tới. Thêm sinh nhật hoặc ngày '
                        'giỗ để không bỏ lỡ ngày quan trọng.',
                  );
                }
                final preview = items.take(5).toList(growable: false);
                return SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Column(
                    children: [
                      for (var index = 0; index < preview.length; index++) ...[
                        _UpcomingEventRow(
                          occurrence: preview[index],
                          today: snapshot.date,
                          onTap: () => _openEventEditor(preview[index]),
                        ),
                        if (index < preview.length - 1)
                          const Divider(height: 18),
                      ],
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            const SectionTitle(
              title: 'Ghi chú gần đây',
              subtitle: 'Ghi chú cập nhật gần nhất trên thiết bị',
            ),
            const SizedBox(height: 10),
            notes.when(
              loading:
                  () => const SurfaceCard(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        SizedBox(width: 12),
                        Expanded(child: Text('Đang tải ghi chú…')),
                      ],
                    ),
                  ),
              error:
                  (error, _) => _ErrorHint(
                    message: 'Không tải được ghi chú gần đây.',
                    onRetry: () => ref.invalidate(notesProvider),
                  ),
              data: (items) {
                if (items.isEmpty) {
                  return const _EmptyHint(
                    icon: Icons.sticky_note_2_outlined,
                    message:
                        'Chưa có ghi chú. Ghi lại việc cần làm hoặc điều cần '
                        'nhớ để xem nhanh tại đây.',
                  );
                }
                final preview = items.take(3).toList(growable: false);
                return SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      for (var index = 0; index < preview.length; index++) ...[
                        _RecentNoteRow(
                          note: preview[index],
                          now: _now,
                          onTap: () => _openNoteEditor(preview[index]),
                        ),
                        if (index < preview.length - 1)
                          const Divider(height: 18),
                      ],
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            const SectionTitle(
              title: 'Văn khấn gợi ý',
              subtitle: 'Gợi ý theo ngày âm; chỉ tham khảo, không bắt buộc',
            ),
            const SizedBox(height: 10),
            prayerAsync.when(
              loading:
                  () => const SurfaceCard(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        ),
                        SizedBox(width: 12),
                        Expanded(child: Text('Đang mở thư viện văn khấn…')),
                      ],
                    ),
                  ),
              error:
                  (error, _) => _ErrorHint(
                    message: 'Không tải được thư viện văn khấn.',
                    onRetry: () => ref.invalidate(prayerLibraryProvider),
                  ),
              data: (_) {
                final article = snapshot.suggestedPrayer;
                if (article == null) {
                  return const _EmptyHint(
                    icon: Icons.menu_book_outlined,
                    message: 'Chưa có bài văn khấn phù hợp để gợi ý.',
                  );
                }
                return _SuggestedPrayerCard(article: article);
              },
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Làm mới'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _goToCalendar,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: const Text('Về Lịch'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              'Thông tin ngày tốt/xấu, giờ hoàng đạo, hướng xuất hành và văn '
              'khấn chỉ mang tính tham khảo theo truyền thống; không thay thế '
              'khuyến nghị an toàn giao thông, thời tiết, sức khỏe hay lịch '
              'trình thực tế.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TodayHeroCard extends StatelessWidget {
  const _TodayHeroCard({required this.snapshot});

  final TodayOverviewSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onHero = scheme.onPrimary;
    final date = snapshot.date;
    final lunar = snapshot.lunar;
    final almanac = snapshot.almanac;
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                VietnamCalendarEngine.weekdayLabel(date.weekday),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: onHero.withValues(alpha: 0.9),
                ),
              ),
              _HeroPill(label: 'Năm ${almanac.yearCanChi.name}'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    '${date.day}',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: onHero,
                      fontSize: 64,
                      height: 0.95,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Padding(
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
              ),
            ],
          ),
          const SizedBox(height: 18),
          _HeroPanel(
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
                const SizedBox(height: 6),
                Text(
                  'Ngày ${almanac.dayCanChi.name} • Tháng '
                  '${almanac.monthCanChiLabel} • Năm ${almanac.yearCanChi.name}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: onHero.withValues(alpha: 0.92),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _HeroPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tiết khí',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: onHero.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  snapshot.solarTermLabel,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Trực ngày',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: onHero.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${almanac.truc.name} • '
                  '${almanac.truc.isGood ? 'Ngày tốt theo Trực' : 'Ngày xấu theo Trực'}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w700,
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

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final onHero = Theme.of(context).colorScheme.onPrimary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: onHero.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: foreground, size: 20),
          ),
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
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectionsCard extends StatelessWidget {
  const _DirectionsCard({required this.almanac});

  final AlmanacInfo almanac;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.explore_outlined,
              color: scheme.onSecondaryContainer,
              size: 20,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Hướng Tài Thần',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            almanac.taiThan.direction,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.secondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Hướng Hỷ Thần',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            almanac.hyThan.direction,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.secondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherOverviewCard extends StatelessWidget {
  const _WeatherOverviewCard({required this.weather, required this.onRetry});

  final AsyncValue<WeatherData?> weather;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return weather.when(
      loading:
          () => const SurfaceCard(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
                SizedBox(width: 12),
                Expanded(child: Text('Đang tải thời tiết hôm nay…')),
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
                    'Thời tiết chưa khả dụng. Lịch và sự kiện vẫn hoạt động '
                    'bình thường.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Thử lại',
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
      data: (data) {
        if (data == null) {
          return const SurfaceCard(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.location_off_outlined),
                SizedBox(width: 12),
                Expanded(child: Text('Chưa có dữ liệu thời tiết hiện tại.')),
              ],
            ),
          );
        }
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
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _weatherIcon(data.current.weatherCode),
                  color: scheme.onSecondaryContainer,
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
                            'Thời tiết hôm nay • ${data.locationName}',
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        if (data.isStale)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Dữ liệu lưu',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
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
                      'Cập nhật lúc ${_formatTime(data.fetchedAt)} • Open-Meteo',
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
      },
    );
  }
}

class _UpcomingEventRow extends StatelessWidget {
  const _UpcomingEventRow({
    required this.occurrence,
    required this.today,
    required this.onTap,
  });

  final EventOccurrence occurrence;
  final SolarDate today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final event = occurrence.event;
    final relative = relativeEventDayLabel(occurrence.date, today);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(_eventIcon(event.kind), color: scheme.onSecondaryContainer),
      ),
      title: Text(event.title),
      subtitle: Text(
        '${event.kind.label} • ${occurrence.date.display}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        relative,
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _RecentNoteRow extends StatelessWidget {
  const _RecentNoteRow({
    required this.note,
    required this.now,
    required this.onTap,
  });

  final NoteItem note;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          Icons.sticky_note_2_outlined,
          color: scheme.onPrimaryContainer,
        ),
      ),
      title: Text(note.title),
      subtitle:
          note.content.trim().isEmpty
              ? null
              : Text(
                note.content.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
      trailing: Text(
        relativeTimeLabel(note.updatedAt, now),
        style: theme.textTheme.labelSmall?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _SuggestedPrayerCard extends StatelessWidget {
  const _SuggestedPrayerCard({required this.article});

  final PrayerArticle article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SurfaceCard(
      semanticLabel:
          'Bài gợi ý: ${article.title}, ${article.category}; mở chi tiết',
      onTap: () {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => PrayerDetailScreen(article: article),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.menu_book_outlined,
                  color: scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(article.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${article.category} • ${article.occasion}',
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
          const SizedBox(height: 10),
          Text(
            article.intro,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SurfaceCard(
      child: Row(
        children: [
          Icon(icon, color: scheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorHint extends StatelessWidget {
  const _ErrorHint({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SurfaceCard(
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: scheme.error),
          const SizedBox(width: 12),
          Expanded(child: Text(message, style: theme.textTheme.bodyMedium)),
          IconButton(
            tooltip: 'Thử lại',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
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

String _formatTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$hour:$minute $day/$month';
}
