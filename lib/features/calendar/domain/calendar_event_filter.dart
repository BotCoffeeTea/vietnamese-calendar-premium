import '../../events/domain/event_models.dart';
import '../../events/domain/event_occurrence.dart';
import '../../events/domain/event_recurrence.dart';
import 'solar_date.dart';

/// Loại sự kiện dùng cho bộ lọc trong tab Lịch.
///
/// Bốn loại này phân loại đủ mọi [EventKind]: “Việc cần làm” gồm các sự kiện
/// không thuộc giỗ, sinh nhật hay kỷ niệm (khác, sự kiện âm lịch và sự kiện
/// dương lịch).
enum CalendarEventTypeFilter {
  deathAnniversary('Giỗ'),
  birthday('Sinh nhật'),
  anniversary('Kỷ niệm'),
  task('Việc cần làm');

  const CalendarEventTypeFilter(this.label);

  final String label;

  bool matches(AppEvent event) {
    switch (this) {
      case deathAnniversary:
        return event.kind == EventKind.deathAnniversary;
      case birthday:
        return event.kind == EventKind.birthday;
      case anniversary:
        return event.kind == EventKind.anniversary;
      case task:
        return event.kind == EventKind.other ||
            event.kind == EventKind.lunarEvent ||
            event.kind == EventKind.solarEvent;
    }
  }
}

/// Nguồn sự kiện dùng cho bộ lọc trong tab Lịch.
///
/// Ba nguồn này phân loại đủ mọi sự kiện: sự kiện theo lịch âm, theo lịch
/// dương (đều thuộc nguồn lịch) và sự kiện cá nhân (ngày giỗ, sinh nhật do
/// người dùng tạo).
enum CalendarEventSourceFilter {
  lunar('Lịch âm'),
  solar('Lịch dương'),
  personal('Cá nhân');

  const CalendarEventSourceFilter(this.label);

  final String label;

  bool matches(AppEvent event) {
    switch (this) {
      case lunar:
        return event.source == EventSource.calendar &&
            event.calendarType == CalendarType.lunar;
      case solar:
        return event.source == EventSource.calendar &&
            event.calendarType == CalendarType.solar;
      case personal:
        return event.source == EventSource.personal;
    }
  }
}

/// Lựa chọn bộ lọc sự kiện của tab Lịch (theo loại, nguồn và nhóm).
///
/// Trong cùng một nhóm, các lựa chọn kết hợp theo kiểu “hoặc”; giữa các nhóm
/// kết hợp theo kiểu “và”. Nhóm rỗng nghĩa là không lọc theo chiều đó.
class CalendarEventFilter {
  const CalendarEventFilter({
    this.types = const <CalendarEventTypeFilter>{},
    this.sources = const <CalendarEventSourceFilter>{},
    this.categories = const <EventCategory>{},
  });

  static const CalendarEventFilter none = CalendarEventFilter();

  final Set<CalendarEventTypeFilter> types;
  final Set<CalendarEventSourceFilter> sources;
  final Set<EventCategory> categories;

  bool get isActive =>
      types.isNotEmpty || sources.isNotEmpty || categories.isNotEmpty;

  bool matches(AppEvent event) {
    if (types.isNotEmpty && !types.any((type) => type.matches(event))) {
      return false;
    }
    if (sources.isNotEmpty && !sources.any((source) => source.matches(event))) {
      return false;
    }
    if (categories.isNotEmpty && !categories.contains(event.category)) {
      return false;
    }
    return true;
  }

  List<AppEvent> apply(Iterable<AppEvent> events) =>
      events.where(matches).toList(growable: false);

  List<EventOccurrence> filterOccurrences(Iterable<EventOccurrence> items) =>
      items.where((item) => matches(item.event)).toList(growable: false);

  CalendarEventFilter toggleType(CalendarEventTypeFilter value) {
    return CalendarEventFilter(
      types: _toggled(types, value),
      sources: sources,
      categories: categories,
    );
  }

  CalendarEventFilter toggleSource(CalendarEventSourceFilter value) {
    return CalendarEventFilter(
      types: types,
      sources: _toggled(sources, value),
      categories: categories,
    );
  }

  CalendarEventFilter toggleCategory(EventCategory value) {
    return CalendarEventFilter(
      types: types,
      sources: sources,
      categories: _toggled(categories, value),
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'types': _names(types),
      'sources': _names(sources),
      'categories': _names(categories),
    };
  }

  static List<String> _names(Iterable<Enum> values) =>
      values.map((value) => value.name).toList(growable: false);

  factory CalendarEventFilter.fromJson(Map<String, Object?> json) {
    return CalendarEventFilter(
      types: _parse(json['types'], CalendarEventTypeFilter.values),
      sources: _parse(json['sources'], CalendarEventSourceFilter.values),
      categories: _parse(json['categories'], EventCategory.values),
    );
  }

  static Set<T> _toggled<T>(Set<T> current, T value) {
    final next = Set<T>.of(current);
    if (!next.add(value)) next.remove(value);
    return Set<T>.unmodifiable(next);
  }

  static Set<T> _parse<T extends Enum>(Object? raw, List<T> values) {
    if (raw is! List) return Set<T>.unmodifiable(<T>{});
    final names = raw.whereType<String>().toSet();
    return Set<T>.unmodifiable(
      values.where((value) => names.contains(value.name)),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CalendarEventFilter &&
        _sameSet(types, other.types) &&
        _sameSet(sources, other.sources) &&
        _sameSet(categories, other.categories);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAllUnordered(types),
        Object.hashAllUnordered(sources),
        Object.hashAllUnordered(categories),
      );

  static bool _sameSet<T>(Set<T> a, Set<T> b) {
    return a.length == b.length && a.containsAll(b);
  }
}

/// Đếm số lần xuất hiện khớp bộ lọc trong khoảng [start]–[end].
int countFilteredOccurrences({
  required Iterable<AppEvent> events,
  required CalendarEventFilter filter,
  required SolarDate start,
  required SolarDate end,
}) {
  if (end.compareTo(start) < 0) return 0;
  var count = 0;
  for (final event in events) {
    if (!filter.matches(event)) continue;
    count += EventRecurrence.occurrencesBetween(event, start, end).length;
  }
  return count;
}
