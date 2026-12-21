import 'package:flutter/foundation.dart';

/// Một ngày dương lịch (Gregorian) trong phạm vi ứng dụng.
@immutable
class SolarDate implements Comparable<SolarDate> {
  const SolarDate({required this.year, required this.month, required this.day});

  final int year;
  final int month;
  final int day;

  static const int minYear = 1800;
  static const int maxYear = 2199;

  factory SolarDate.fromYmd(int year, int month, int day) {
    if (!isValidDate(year, month, day)) {
      throw ArgumentError('Ngày dương lịch không hợp lệ: $day/$month/$year');
    }
    return SolarDate(year: year, month: month, day: day);
  }

  factory SolarDate.fromDateTime(DateTime value) {
    return SolarDate(year: value.year, month: value.month, day: value.day);
  }

  static bool isValidDate(int year, int month, int day) {
    if (month < 1 || month > 12) return false;
    if (day < 1) return false;
    return day <= daysInMonth(year, month);
  }

  static int daysInMonth(int year, int month) {
    return DateTime.utc(year, month + 1, 0).day;
  }

  DateTime toDateTime() => DateTime.utc(year, month, day);

  /// Số ngày Julius theo lịch Gregory.
  int get julianDay {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;
  }

  /// 1 = thứ Hai ... 7 = Chủ nhật.
  int get weekday => toDateTime().weekday;

  SolarDate addDays(int days) {
    return SolarDate.fromDateTime(
      toDateTime().add(Duration(days: days)),
    );
  }

  int differenceInDays(SolarDate other) {
    return toDateTime().difference(other.toDateTime()).inDays;
  }

  String get iso => '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  String get display => '${day.toString().padLeft(2, '0')}/'
      '${month.toString().padLeft(2, '0')}/$year';

  @override
  int compareTo(SolarDate other) {
    final byYear = year.compareTo(other.year);
    if (byYear != 0) return byYear;
    final byMonth = month.compareTo(other.month);
    if (byMonth != 0) return byMonth;
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) {
    return other is SolarDate &&
        other.year == year &&
        other.month == month &&
        other.day == day;
  }

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => display;
}
