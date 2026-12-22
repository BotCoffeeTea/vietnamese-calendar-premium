import '../../calendar/domain/calendar_event_filter.dart';
import 'event_list_sort.dart';
import 'event_models.dart';

/// Lựa chọn lọc và sắp xếp của tab Sự kiện.
///
/// Dùng lại mô hình [CalendarEventFilter] của tab Lịch nhưng lưu riêng trên
/// thiết bị, không nằm trong `AppSettings` hay dữ liệu đồng bộ E2EE.
class EventListQuery {
  const EventListQuery({
    this.filter = CalendarEventFilter.none,
    this.sort = EventListSort.nextOccurrence,
  });

  static const EventListQuery defaults = EventListQuery();

  final CalendarEventFilter filter;
  final EventListSort sort;

  bool get hasActiveFilter => filter.isActive;

  bool get isDefault =>
      !filter.isActive && sort == EventListSort.nextOccurrence;

  EventListQuery withFilter(CalendarEventFilter filter) =>
      EventListQuery(filter: filter, sort: sort);

  EventListQuery withSort(EventListSort sort) =>
      EventListQuery(filter: filter, sort: sort);

  EventListQuery toggleType(CalendarEventTypeFilter value) =>
      withFilter(filter.toggleType(value));

  EventListQuery toggleSource(CalendarEventSourceFilter value) =>
      withFilter(filter.toggleSource(value));

  EventListQuery toggleCategory(EventCategory value) =>
      withFilter(filter.toggleCategory(value));

  EventListQuery clearFilter() => withFilter(CalendarEventFilter.none);

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'filter': filter.toJson(),
      'sort': sort.name,
    };
  }

  factory EventListQuery.fromJson(Map<String, Object?> json) {
    final rawFilter = json['filter'];
    final rawSort = json['sort'];
    return EventListQuery(
      filter: rawFilter is Map
          ? CalendarEventFilter.fromJson(rawFilter.cast<String, Object?>())
          : CalendarEventFilter.none,
      sort: EventListSort.fromName(rawSort is String ? rawSort : null),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EventListQuery && filter == other.filter && sort == other.sort;

  @override
  int get hashCode => Object.hash(filter, sort);
}
