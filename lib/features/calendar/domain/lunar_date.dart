import 'package:flutter/foundation.dart';

/// Một ngày âm lịch Việt Nam.
@immutable
class LunarDate implements Comparable<LunarDate> {
  const LunarDate({
    required this.day,
    required this.month,
    required this.year,
    this.isLeap = false,
  });

  final int day;
  final int month;
  final int year;
  final bool isLeap;

  static const int minYear = 1799;
  static const int maxYear = 2200;

  String get monthLabel => isLeap ? 'Tháng $month nhuận' : 'Tháng $month';

  String get display =>
      '${day.toString().padLeft(2, '0')}/'
      '${month.toString().padLeft(2, '0')}${isLeap ? ' nhuận' : ''}/$year';

  String get shortDisplay =>
      '$day/${month.toString().padLeft(2, '0')}${isLeap ? 'N' : ''}';

  @override
  int compareTo(LunarDate other) {
    final byYear = year.compareTo(other.year);
    if (byYear != 0) return byYear;
    final byMonth = month.compareTo(other.month);
    if (byMonth != 0) return byMonth;
    final byLeap = (isLeap ? 1 : 0).compareTo(other.isLeap ? 1 : 0);
    if (byLeap != 0) return byLeap;
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) {
    return other is LunarDate &&
        other.year == year &&
        other.month == month &&
        other.day == day &&
        other.isLeap == isLeap;
  }

  @override
  int get hashCode => Object.hash(year, month, day, isLeap);

  @override
  String toString() => display;
}
