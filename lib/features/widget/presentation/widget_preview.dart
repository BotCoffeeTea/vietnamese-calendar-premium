import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/widget_models.dart';

/// Mô phỏng giao diện widget thật cho bốn kích thước trong Preview Studio.
///
/// Chỉ dùng dữ liệu [WidgetPayload] lấy từ hệ thống hiện tại; khi
/// [WidgetPayload.isSample] là true sẽ hiện nhãn “Dữ liệu mẫu”.
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({
    super.key,
    required this.config,
    required this.payload,
    required this.now,
  });

  final WidgetConfig config;
  final WidgetPayload payload;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final lightness = _isDark(context);
    final palette = _WidgetPalette.from(config, lightness);
    final logicalSize = switch (config.size) {
      WidgetSize.small => const Size(150, 150),
      WidgetSize.medium => const Size(220, 220),
      WidgetSize.wide => const Size(360, 180),
      WidgetSize.large => const Size(360, 360),
    };
    return AspectRatio(
      aspectRatio: logicalSize.width / logicalSize.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: ColoredBox(
          color: palette.background,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: logicalSize.width,
                  height: logicalSize.height,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(config.textSize.scale),
                    ),
                    child: _buildContent(context, palette),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  bool _isDark(BuildContext context) {
    switch (config.themeMode) {
      case WidgetThemeMode.dark:
        return true;
      case WidgetThemeMode.light:
        return false;
      case WidgetThemeMode.system:
        return Theme.of(context).brightness == Brightness.dark;
    }
  }

  Widget _buildContent(BuildContext context, _WidgetPalette palette) {
    switch (config.size) {
      case WidgetSize.small:
        return _SmallPreview(
          config: config,
          payload: payload,
          palette: palette,
          clock: _clockLabel(now, config.use24Hour),
        );
      case WidgetSize.medium:
        return _MediumPreview(
          config: config,
          payload: payload,
          palette: palette,
          clock: _clockLabel(now, config.use24Hour),
        );
      case WidgetSize.wide:
        return _WidePreview(
          config: config,
          payload: payload,
          palette: palette,
          clock: _clockLabel(now, config.use24Hour),
        );
      case WidgetSize.large:
        return _LargePreview(
          config: config,
          payload: payload,
          palette: palette,
          clock: _clockLabel(now, config.use24Hour),
        );
    }
  }
}

String _clockLabel(DateTime value, bool use24Hour) {
  if (use24Hour) {
    return '${value.hour.toString().padLeft(2, '0')}:'
        '${value.minute.toString().padLeft(2, '0')}';
  }
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final suffix = value.hour < 12 ? 'SA' : 'CN';
  return '${hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')} $suffix';
}

class _WidgetPalette {
  const _WidgetPalette({
    required this.background,
    required this.surface,
    required this.accent,
    required this.onAccent,
    required this.text,
    required this.muted,
    required this.border,
  });

  final Color background;
  final Color surface;
  final Color accent;
  final Color onAccent;
  final Color text;
  final Color muted;
  final Color border;

  factory _WidgetPalette.from(WidgetConfig config, bool isDark) {
    if (isDark) {
      final accent = switch (config.colorTheme) {
        WidgetColorTheme.jade => const Color(0xFF7DD3C7),
        WidgetColorTheme.ivory => const Color(0xFFE7DFD0),
        WidgetColorTheme.champagne => const Color(0xFFD8B96B),
      };
      return _WidgetPalette(
        background: const Color(0xFF0B1F1D),
        surface: const Color(0xFF13312E),
        accent: accent,
        onAccent: AppColors.darkSurface,
        text: const Color(0xFFF2F7F4),
        muted: const Color(0xFFB7C9C5),
        border: const Color(0xFF2B4A46),
      );
    }
    switch (config.colorTheme) {
      case WidgetColorTheme.jade:
        return const _WidgetPalette(
          background: AppColors.ivory,
          surface: AppColors.jadePale,
          accent: AppColors.jade,
          onAccent: Colors.white,
          text: AppColors.ink,
          muted: AppColors.inkSoft,
          border: AppColors.outlineSoft,
        );
      case WidgetColorTheme.ivory:
        return const _WidgetPalette(
          background: AppColors.ivoryDeep,
          surface: AppColors.ivory,
          accent: AppColors.ink,
          onAccent: AppColors.ivory,
          text: AppColors.ink,
          muted: AppColors.inkSoft,
          border: AppColors.outline,
        );
      case WidgetColorTheme.champagne:
        return const _WidgetPalette(
          background: AppColors.champagneSoft,
          surface: AppColors.ivory,
          accent: AppColors.champagne,
          onAccent: AppColors.ink,
          text: AppColors.ink,
          muted: AppColors.inkSoft,
          border: AppColors.outline,
        );
    }
  }
}

class _SmallPreview extends StatelessWidget {
  const _SmallPreview({
    required this.config,
    required this.payload,
    required this.palette,
    required this.clock,
  });

  final WidgetConfig config;
  final WidgetPayload payload;
  final _WidgetPalette palette;
  final String clock;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (config.showClock)
            Text(
              clock,
              style: TextStyle(
                color: palette.accent,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          if (config.showWeekday)
            Text(
              payload.weekdayLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.text,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          const Spacer(),
          if (config.showSolarDate)
            Text(
              '${payload.solarDay}/${payload.solarMonth}',
              style: TextStyle(
                color: palette.text,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (config.showLunarDate)
            Text(
              'ÂL ${payload.lunarShortLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 10),
            ),
          Row(
            children: [
              if (config.showEventDots &&
                  payload.eventTotalCount > 0 &&
                  payload.events.isNotEmpty)
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: palette.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              if (payload.isSample) ...[
                const SizedBox(width: 4),
                Text(
                  'Mẫu',
                  style: TextStyle(color: palette.muted, fontSize: 8),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MediumPreview extends StatelessWidget {
  const _MediumPreview({
    required this.config,
    required this.payload,
    required this.palette,
    required this.clock,
  });

  final WidgetConfig config;
  final WidgetPayload payload;
  final _WidgetPalette palette;
  final String clock;

  @override
  Widget build(BuildContext context) {
    final WidgetEventEntry? event =
        payload.events.isEmpty ? null : payload.events.first;
    final WidgetEventEntry? shownEvent = config.showEvents ? event : null;
    final remaining =
        shownEvent == null ? 0 : (payload.eventTotalCount - 1).clamp(0, 9999);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (config.showClock)
                      Text(
                        clock,
                        style: TextStyle(
                          color: palette.accent,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                    if (config.showWeekday)
                      Text(
                        payload.weekdayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.text,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              if (payload.isSample) _SampleBadge(palette: palette),
            ],
          ),
          const SizedBox(height: 4),
          if (config.showSolarDate)
            Text(
              'Dương ${payload.solarDay}/${payload.solarMonth}/${payload.solarYear}',
              style: TextStyle(
                color: palette.text,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (config.showLunarDate)
            Text(
              'Âm ${payload.lunarDay}/${payload.lunarMonth}/${payload.lunarYear}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 10),
            ),
          if (config.showCanChi) ...[
            const SizedBox(height: 3),
            Text(
              '${payload.dayCanChi} • ${payload.monthCanChiLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 9),
            ),
          ],
          const Spacer(),
          Row(
            children: [
              if (config.showEventDots && payload.eventTotalCount > 0)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: palette.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              Expanded(
                child: Text(
                  shownEvent != null
                      ? (config.hideEventTitles
                          ? 'Sự kiện hôm nay'
                          : '${shownEvent.title}${shownEvent.isToday ? ' • Hôm nay' : ' • ${shownEvent.date}'}')
                      : (payload.eventTotalCount == 0
                          ? 'Không có sự kiện sắp tới'
                          : 'Sự kiện sắp tới'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (remaining > 0)
            Text(
              '+$remaining sự kiện khác',
              style: TextStyle(color: palette.muted, fontSize: 9),
            ),
        ],
      ),
    );
  }
}

class _WidePreview extends StatelessWidget {
  const _WidePreview({
    required this.config,
    required this.payload,
    required this.palette,
    required this.clock,
  });

  final WidgetConfig config;
  final WidgetPayload payload;
  final _WidgetPalette palette;
  final String clock;

  @override
  Widget build(BuildContext context) {
    final month = _monthFor(payload, 0);
    final event = payload.events.isEmpty ? null : payload.events.first;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _HeaderRow(
                  config: config,
                  payload: payload,
                  palette: palette,
                  clock: clock,
                  compact: true,
                ),
              ),
              if (payload.isSample) _SampleBadge(palette: palette),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child:
                      config.showMonthCalendar
                          ? _MonthGrid(
                            month: month,
                            config: config,
                            palette: palette,
                            compact: true,
                          )
                          : const SizedBox.shrink(),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (config.showEvents)
                        Text(
                          event == null
                              ? 'Không có sự kiện sắp tới'
                              : (config.hideEventTitles
                                  ? 'Sự kiện gần nhất'
                                  : '${event.title} • ${event.date}'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (config.showEventDots && payload.eventTotalCount > 1)
                        Text(
                          '+${payload.eventTotalCount - 1} sự kiện khác',
                          style: TextStyle(color: palette.muted, fontSize: 8),
                        ),
                      const Spacer(),
                      Text(
                        'Chạm ngày để mở chi tiết',
                        maxLines: 2,
                        style: TextStyle(color: palette.muted, fontSize: 8),
                      ),
                    ],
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

class _LargePreview extends StatelessWidget {
  const _LargePreview({
    required this.config,
    required this.payload,
    required this.palette,
    required this.clock,
  });

  final WidgetConfig config;
  final WidgetPayload payload;
  final _WidgetPalette palette;
  final String clock;

  @override
  Widget build(BuildContext context) {
    final month = _monthFor(payload, 0);
    final events =
        config.showEvents
            ? payload.events.take(config.eventLimit).toList(growable: false)
            : const <WidgetEventEntry>[];
    final remaining =
        events.isEmpty
            ? 0
            : (payload.eventTotalCount - events.length).clamp(0, 9999);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _HeaderRow(
                  config: config,
                  payload: payload,
                  palette: palette,
                  clock: clock,
                  compact: true,
                ),
              ),
              if (payload.isSample) _SampleBadge(palette: palette),
            ],
          ),
          const SizedBox(height: 3),
          Expanded(
            flex: 5,
            child:
                config.showMonthCalendar
                    ? _MonthGrid(
                      month: month,
                      config: config,
                      palette: palette,
                      compact: false,
                    )
                    : const SizedBox.shrink(),
          ),
          const SizedBox(height: 3),
          if (config.showEvents)
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    events.isEmpty
                        ? 'Không có sự kiện sắp tới'
                        : (config.hideEventTitles
                            ? '${events.length} sự kiện sắp tới'
                            : eventSummary(events.first)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (!config.hideEventTitles)
                    for (final event in events.skip(1).take(2))
                      Text(
                        eventSummary(event),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: palette.muted, fontSize: 8),
                      ),
                  if (remaining > 0)
                    Text(
                      '+$remaining sự kiện khác',
                      style: TextStyle(color: palette.muted, fontSize: 8),
                    ),
                ],
              ),
            ),
          if (config.showSolarTerm || config.showCanChi || config.showPhongThuy)
            Text(
              _traditionalLine(config, payload),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 7.5),
            ),
          if (_thanNgayLine(config, payload).isNotEmpty)
            Text(
              _thanNgayLine(config, payload),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 7.5),
            ),
          if (payload.holidays.isNotEmpty && config.showEvents)
            Text(
              'Lễ: ${payload.holidays.first.name} • ${payload.holidays.first.date}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: palette.muted, fontSize: 7.5),
            ),
        ],
      ),
    );
  }
}

String eventSummary(WidgetEventEntry event) {
  return '${event.title} • ${event.isToday ? 'Hôm nay' : event.date}';
}

String _thanNgayLine(WidgetConfig config, WidgetPayload payload) {
  final name = payload.thanNgayName.trim();
  if (!config.showPhongThuy || name.isEmpty) return '';
  final status = payload.isHoangDao ? 'hoàng đạo' : 'hắc đạo';
  return 'Thần ngày: $name • Ngày $status';
}

String _traditionalLine(WidgetConfig config, WidgetPayload payload) {
  final parts = <String>[];
  if (config.showCanChi) {
    parts.add('Can Chi: ${payload.dayCanChi}');
  }
  if (config.showSolarTerm && payload.solarTermLabel.isNotEmpty) {
    parts.add('Tiết khí: ${payload.solarTermLabel}');
  }
  if (config.showPhongThuy) {
    parts.add(
      'Trực: ${payload.trucName} (${payload.trucGood ? 'tốt' : 'xấu'})',
    );
    if (payload.goodStars.isNotEmpty) {
      parts.add('Sao tốt: ${payload.goodStars.join(', ')}');
    }
    if (payload.badStars.isNotEmpty) {
      parts.add('Sao xấu: ${payload.badStars.join(', ')}');
    }
    if (payload.auspiciousHours.isNotEmpty) {
      parts.add('Giờ hoàng đạo: ${payload.auspiciousHours.first}');
    }
    parts.add(
      'Tài Thần: ${payload.taiThanDirection} • '
      'Hỷ Thần: ${payload.hyThanDirection}',
    );
  }
  return parts.join(' • ');
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.config,
    required this.payload,
    required this.palette,
    required this.clock,
    required this.compact,
  });

  final WidgetConfig config;
  final WidgetPayload payload;
  final _WidgetPalette palette;
  final String clock;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dateParts = <String>[
      if (config.showWeekday) payload.weekdayLabel,
      if (config.showSolarDate)
        '${payload.solarDay}/${payload.solarMonth}/${payload.solarYear}',
      if (config.showLunarDate) 'ÂL ${payload.lunarShortLabel}',
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (config.showClock)
          Text(
            clock,
            style: TextStyle(
              color: palette.accent,
              fontSize: compact ? 20 : 26,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
        if (config.showClock && dateParts.isNotEmpty) const SizedBox(width: 8),
        Expanded(
          child: Text(
            dateParts.join(' • '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.text,
              fontSize: compact ? 9 : 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.config,
    required this.palette,
    required this.compact,
  });

  final WidgetMonthData? month;
  final WidgetConfig config;
  final _WidgetPalette palette;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final data = month;
    if (data == null) return const SizedBox.shrink();
    final leading = data.firstWeekday - 1;
    final cells = <Widget>[];
    const weekdays = <String>['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
    for (final weekday in weekdays) {
      cells.add(
        Center(
          child: Text(
            weekday,
            style: TextStyle(
              color: palette.muted,
              fontSize: compact ? 7 : 8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }
    for (var i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (final day in data.days) {
      cells.add(
        _MonthCell(
          day: day,
          config: config,
          palette: palette,
          compact: compact,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          data.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: palette.text,
            fontSize: compact ? 8 : 9,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Expanded(
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: cells.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.9,
            ),
            itemBuilder: (context, index) => cells[index],
          ),
        ),
      ],
    );
  }
}

class _MonthCell extends StatelessWidget {
  const _MonthCell({
    required this.day,
    required this.config,
    required this.palette,
    required this.compact,
  });

  final WidgetMonthDay day;
  final WidgetConfig config;
  final _WidgetPalette palette;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(0.5),
      decoration: BoxDecoration(
        color: day.isToday ? palette.accent : Colors.transparent,
        borderRadius: BorderRadius.circular(4),
        border:
            day.isHoliday
                ? Border.all(color: palette.accent.withValues(alpha: 0.45))
                : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${day.solarDay}',
            style: TextStyle(
              color: day.isToday ? palette.onAccent : palette.text,
              fontSize: compact ? 7 : 8.5,
              fontWeight: FontWeight.w700,
              height: 1,
            ),
          ),
          if (config.showLunarDate)
            Text(
              day.lunarLeap ? '${day.lunarDay}N' : '${day.lunarDay}',
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(
                color:
                    day.isToday
                        ? palette.onAccent.withValues(alpha: 0.85)
                        : palette.muted,
                fontSize: compact ? 5.5 : 6.5,
                height: 1.1,
              ),
            ),
          if (config.showEventDots && day.hasEvent)
            Container(
              width: 3.5,
              height: 3.5,
              decoration: BoxDecoration(
                color: day.isToday ? palette.onAccent : palette.accent,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}

class _SampleBadge extends StatelessWidget {
  const _SampleBadge({required this.palette});

  final _WidgetPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Dữ liệu mẫu',
        style: TextStyle(
          color: palette.accent,
          fontSize: 7,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

WidgetMonthData? _monthFor(WidgetPayload payload, int offset) {
  for (final month in payload.months) {
    if (month.offset == offset) return month;
  }
  return payload.months.isEmpty ? null : payload.months.first;
}
