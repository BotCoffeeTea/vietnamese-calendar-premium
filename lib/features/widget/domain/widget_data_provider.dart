import '../../calendar/domain/holidays.dart';
import '../../calendar/domain/lich_phap_catalog.dart';
import '../../calendar/domain/lich_phap_engine.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../../events/domain/event_countdown.dart';
import '../../events/domain/event_models.dart';
import '../../events/domain/event_recurrence.dart';
import 'widget_models.dart';

/// Tạo dữ liệu cho widget từ Calendar Engine, lịch pháp và sự kiện hiện có.
///
/// Lớp này chỉ đóng gói dữ liệu đã có; không tạo Calendar Engine thứ hai,
/// không thêm dữ liệu phong thủy chưa xác minh và không gọi mạng.
class WidgetDataProvider {
  const WidgetDataProvider({this.catalog});

  final LichPhapCatalog? catalog;

  static const int _maxPayloadEvents = 10;
  static const int _monthOffsets = 1;

  WidgetPayload build({
    required List<AppEvent> events,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final date = SolarDate.fromDateTime(current);
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final almanac = VietnamCalendarEngine.almanacFor(date);
    LichPhapDayInfo? lichPhap;
    final loadedCatalog = catalog;
    if (loadedCatalog != null) {
      lichPhap = LichPhapDayInfo.compute(solar: date, catalog: loadedCatalog);
    }

    final countdowns = upcomingEventCountdowns(events, date);
    final eventEntries = countdowns
        .take(_maxPayloadEvents)
        .map(
          (item) => WidgetEventEntry(
            title: item.event.title,
            kindLabel: item.event.kind.label,
            date: item.date.iso,
            daysRemaining: item.daysRemaining,
            isToday: item.daysRemaining == 0,
          ),
        )
        .toList(growable: false);

    final holidays = _upcomingHolidays(date);
    final months = <WidgetMonthData>[];
    for (var offset = -_monthOffsets; offset <= _monthOffsets; offset++) {
      months.add(
        _buildMonth(
          date: date,
          offset: offset,
          events: events,
        ),
      );
    }

    final termOnDate = VietnamCalendarEngine.solarTermOnDate(date);
    final nextTerm = termOnDate == null
        ? VietnamCalendarEngine.nextSolarTerm(date)
        : null;

    final goodStars = lichPhap?.catHits
            .map((entry) => entry.name)
            .toList(growable: false) ??
        const <String>[];
    final badStars = lichPhap?.hungHits
            .map((entry) => entry.name)
            .toList(growable: false) ??
        const <String>[];

    return WidgetPayload(
      generatedAt: current.toIso8601String(),
      date: date.iso,
      solarDay: date.day,
      solarMonth: date.month,
      solarYear: date.year,
      weekday: date.weekday,
      weekdayLabel: VietnamCalendarEngine.weekdayLabel(date.weekday),
      lunarDay: lunar.day,
      lunarMonth: lunar.month,
      lunarYear: lunar.year,
      lunarLeap: lunar.isLeap,
      lunarShortLabel: lunar.isLeap
          ? '${lunar.day}/${lunar.month} nhuận'
          : '${lunar.day}/${lunar.month}',
      lunarDisplay: '${lunar.day}/${lunar.month}/${lunar.year}',
      dayCanChi: almanac.dayCanChi.name,
      monthCanChiLabel: almanac.monthCanChiLabel,
      yearCanChi: almanac.yearCanChi.name,
      solarTermLabel: termOnDate?.label ??
          (nextTerm == null ? '' : 'Tiết khí tới: ${nextTerm.label}'),
      trucName: lichPhap?.truc?.name ?? almanac.truc.name,
      trucGood: almanac.truc.isGood,
      goodStars: goodStars,
      badStars: badStars,
      thanNgayName: lichPhap?.thanNgay?.name ?? '',
      isHoangDao: lichPhap?.isHoangDao ?? false,
      auspiciousHours: almanac.auspiciousHours
          .map((hour) => '${hour.branchName} ${hour.timeRange}')
          .toList(growable: false),
      taiThanDirection: almanac.taiThan.direction,
      hyThanDirection: almanac.hyThan.direction,
      events: eventEntries,
      eventTotalCount: countdowns.length,
      holidays: holidays,
      months: months,
    );
  }

  /// Dữ liệu minh họa cho Preview Studio; có cờ [WidgetPayload.isSample].
  WidgetPayload buildSample() {
    final date = SolarDate(year: 2025, month: 1, day: 29);
    final sampleNow = DateTime(date.year, date.month, date.day, 9, 30);
    final sampleEvents = <AppEvent>[
      AppEvent(
        id: 'sample-birthday',
        title: 'Sinh nhật Minh',
        kind: EventKind.birthday,
        calendarType: CalendarType.solar,
        solarDate: SolarDate(year: 2025, month: 2, day: 2),
        category: EventCategory.birthday,
        createdAt: sampleNow,
        updatedAt: sampleNow,
        source: EventSource.personal,
      ),
      AppEvent(
        id: 'sample-memorial',
        title: 'Giỗ cụ nội',
        kind: EventKind.deathAnniversary,
        calendarType: CalendarType.solar,
        solarDate: SolarDate(year: 2025, month: 1, day: 30),
        category: EventCategory.memorial,
        createdAt: sampleNow,
        updatedAt: sampleNow,
        source: EventSource.personal,
      ),
    ];
    final payload = build(events: sampleEvents, now: sampleNow);
    return WidgetPayload(
      generatedAt: payload.generatedAt,
      date: payload.date,
      solarDay: payload.solarDay,
      solarMonth: payload.solarMonth,
      solarYear: payload.solarYear,
      weekday: payload.weekday,
      weekdayLabel: payload.weekdayLabel,
      lunarDay: payload.lunarDay,
      lunarMonth: payload.lunarMonth,
      lunarYear: payload.lunarYear,
      lunarLeap: payload.lunarLeap,
      lunarShortLabel: payload.lunarShortLabel,
      lunarDisplay: payload.lunarDisplay,
      dayCanChi: payload.dayCanChi,
      monthCanChiLabel: payload.monthCanChiLabel,
      yearCanChi: payload.yearCanChi,
      solarTermLabel: payload.solarTermLabel,
      trucName: payload.trucName,
      trucGood: payload.trucGood,
      goodStars: payload.goodStars,
      badStars: payload.badStars,
      thanNgayName: payload.thanNgayName,
      isHoangDao: payload.isHoangDao,
      auspiciousHours: payload.auspiciousHours,
      taiThanDirection: payload.taiThanDirection,
      hyThanDirection: payload.hyThanDirection,
      events: payload.events,
      eventTotalCount: payload.eventTotalCount,
      holidays: payload.holidays,
      months: payload.months,
      isSample: true,
    );
  }

  WidgetMonthData _buildMonth({
    required SolarDate date,
    required int offset,
    required List<AppEvent> events,
  }) {
    var year = date.year;
    var month = date.month + offset;
    while (month < 1) {
      month += 12;
      year -= 1;
    }
    while (month > 12) {
      month -= 12;
      year += 1;
    }
    final first = SolarDate(year: year, month: month, day: 1);
    final dayCount = SolarDate.daysInMonth(year, month);
    final last = SolarDate(year: year, month: month, day: dayCount);

    final eventCounts = <String, int>{};
    for (final event in events) {
      if (event.isDeleted) continue;
      final occurrences = EventRecurrence.occurrencesBetween(event, first, last);
      for (final occurrence in occurrences) {
        final key = occurrence.iso;
        eventCounts[key] = (eventCounts[key] ?? 0) + 1;
      }
    }

    final holidayNames = <String, String>{};
    try {
      for (final holiday in VietnamHolidays.forSolarYear(year)) {
        if (holiday.date.year == year && holiday.date.month == month) {
          final key = holiday.date.iso;
          final existing = holidayNames[key];
          holidayNames[key] =
              existing == null ? holiday.name : '$existing, ${holiday.name}';
        }
      }
    } on RangeError {
      // Ngoài phạm vi Calendar Engine: để trống, không tự tạo dữ liệu.
    }

    final days = <WidgetMonthDay>[];
    for (var day = 1; day <= dayCount; day++) {
      final solar = SolarDate(year: year, month: month, day: day);
      final lunar = VietnamCalendarEngine.solarToLunar(solar);
      final key = solar.iso;
      final count = eventCounts[key] ?? 0;
      days.add(
        WidgetMonthDay(
          solarDay: day,
          lunarDay: lunar.day,
          lunarMonth: lunar.month,
          lunarLeap: lunar.isLeap,
          isToday: solar == date,
          hasEvent: count > 0,
          eventCount: count,
          isHoliday: holidayNames.containsKey(key),
          holidayName: holidayNames[key] ?? '',
        ),
      );
    }

    return WidgetMonthData(
      offset: offset,
      year: year,
      month: month,
      label: 'Tháng $month/$year',
      firstWeekday: first.weekday,
      days: days,
    );
  }

  List<WidgetHolidayEntry> _upcomingHolidays(SolarDate today) {
    final results = <WidgetHolidayEntry>[];
    for (var year = today.year; year <= today.year + 1; year++) {
      final holidays = <HolidayOccurrence>[];
      try {
        holidays.addAll(VietnamHolidays.forSolarYear(year));
      } on RangeError {
        continue;
      }
      for (final holiday in holidays) {
        if (holiday.date.compareTo(today) < 0) continue;
        results.add(
          WidgetHolidayEntry(
            name: holiday.name,
            date: holiday.date.iso,
            kindLabel: _holidayKindLabel(holiday.kind),
            isToday: holiday.date == today,
          ),
        );
      }
    }
    results.sort((a, b) => a.date.compareTo(b.date));
    return results.take(4).toList(growable: false);
  }

  String _holidayKindLabel(HolidayKind kind) {
    switch (kind) {
      case HolidayKind.official:
        return 'Ngày lễ';
      case HolidayKind.traditional:
        return 'Ngày truyền thống';
      case HolidayKind.commemoration:
        return 'Ngày kỷ niệm';
    }
  }
}
