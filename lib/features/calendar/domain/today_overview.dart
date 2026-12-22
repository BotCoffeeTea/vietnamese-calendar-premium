import '../../prayer_library/domain/prayer_article.dart';
import 'almanac.dart';
import 'lunar_date.dart';
import 'solar_date.dart';
import 'solar_terms.dart';
import 'vietnam_calendar_engine.dart';

/// Dữ liệu tổng hợp cho màn hình Tổng quan hôm nay.
class TodayOverviewSnapshot {
  const TodayOverviewSnapshot({
    required this.date,
    required this.lunar,
    required this.almanac,
    required this.solarTermLabel,
    required this.auspiciousHourLabel,
    required this.suggestedPrayer,
  });

  final SolarDate date;
  final LunarDate lunar;
  final AlmanacInfo almanac;
  final String solarTermLabel;
  final String? auspiciousHourLabel;
  final PrayerArticle? suggestedPrayer;

  factory TodayOverviewSnapshot.build({
    required DateTime now,
    required List<PrayerArticle> prayers,
  }) {
    final date = SolarDate.fromDateTime(now);
    final lunar = VietnamCalendarEngine.solarToLunar(date);
    final almanac = VietnamCalendarEngine.almanacFor(date);
    final termOnDate = VietnamCalendarEngine.solarTermOnDate(date);
    final nextTerm = VietnamCalendarEngine.nextSolarTerm(date);
    final termLabel = termOnDate != null
        ? 'Hôm nay: ${termOnDate.label}'
        : nextTerm != null
            ? 'Tiết khí tới: ${nextTerm.label} • ${nextTerm.date.display}'
            : 'Không có dữ liệu tiết khí';
    return TodayOverviewSnapshot(
      date: date,
      lunar: lunar,
      almanac: almanac,
      solarTermLabel: termLabel,
      auspiciousHourLabel: nextAuspiciousHourLabel(
        now: now,
        almanac: almanac,
      ),
      suggestedPrayer: suggestPrayerArticle(prayers, lunar),
    );
  }
}

/// Giờ hoàng đạo đang diễn ra hoặc gần nhất còn lại trong ngày; nếu đã hết
/// ngày thì gợi ý giờ hoàng đạo đầu tiên của ngày mai.
String? nextAuspiciousHourLabel({
  required DateTime now,
  required AlmanacInfo almanac,
}) {
  final minutes = now.hour * 60 + now.minute;
  String? upcomingLabel;
  int? upcomingStart;
  for (final hour in almanac.auspiciousHours) {
    final label = '${hour.branchName} ${hour.timeRange}';
    if (hour.branchIndex == 0) {
      if (minutes < 60 || minutes >= 23 * 60) {
        return '$label • đang diễn ra';
      }
      if (minutes < 23 * 60 &&
          (upcomingStart == null || 23 * 60 < upcomingStart)) {
        upcomingStart = 23 * 60;
        upcomingLabel = label;
      }
      continue;
    }
    final start = (hour.branchIndex * 2 - 1) * 60;
    final end = start + 120;
    if (minutes >= start && minutes < end) {
      return '$label • đang diễn ra';
    }
    if (start > minutes &&
        (upcomingStart == null || start < upcomingStart)) {
      upcomingStart = start;
      upcomingLabel = label;
    }
  }
  if (upcomingLabel != null && upcomingStart != null) {
    final remaining = upcomingStart - minutes;
    return '$upcomingLabel • ${_durationLabel(remaining)} nữa';
  }
  final tomorrow = SolarDate.fromDateTime(now).addDays(1);
  if (!VietnamCalendarEngine.isSupportedSolarDate(tomorrow)) return null;
  final tomorrowAlmanac = VietnamCalendarEngine.almanacFor(tomorrow);
  final first = tomorrowAlmanac.auspiciousHours.isEmpty
      ? null
      : tomorrowAlmanac.auspiciousHours.first;
  if (first == null) return null;
  return 'Ngày mai • ${first.branchName} ${first.timeRange}';
}

String _durationLabel(int minutes) {
  final hours = minutes ~/ 60;
  final remainingMinutes = minutes % 60;
  if (hours <= 0) return '$remainingMinutes phút';
  if (remainingMinutes == 0) return '$hours giờ';
  return '$hours giờ $remainingMinutes phút';
}

/// Gợi ý bài văn khấn theo ngày âm (chỉ tham khảo, không bắt buộc).
PrayerArticle? suggestPrayerArticle(
  List<PrayerArticle> articles,
  LunarDate lunar,
) {
  if (articles.isEmpty) return null;
  final terms = <String>[];
  if (lunar.month == 1 && lunar.day == 1) {
    terms.addAll(<String>['Tết mùng Một', 'Tết Nguyên Đán', 'Giao thừa']);
  } else if (lunar.day == 15) {
    if (lunar.month == 1) {
      terms.addAll(<String>['Rằm tháng Giêng', 'Nguyên tiêu']);
    } else if (lunar.month == 7) {
      terms.addAll(<String>['Rằm tháng Bảy', 'Vu Lan']);
    } else if (lunar.month == 8) {
      terms.add('Rằm tháng Tám');
    }
    terms.add('Gia tiên ngày rằm');
    terms.add('Rằm');
  } else if (lunar.day == 1) {
    terms.addAll(<String>['Mùng Một', 'mùng Một', 'Thổ Công']);
  } else {
    terms.addAll(<String>['Gia tiên ngày thường', 'ngày thường', 'Gia tiên']);
  }
  for (final term in terms) {
    final normalized = term.toLowerCase();
    for (final article in articles) {
      final haystack =
          '${article.title} ${article.category} ${article.occasion}'
              .toLowerCase();
      if (haystack.contains(normalized)) return article;
    }
  }
  return articles.first;
}

/// Nhãn thời gian tương đối cho danh sách sự kiện/ghi chú.
String relativeTimeLabel(DateTime value, DateTime now) {
  final diff = now.difference(value);
  if (diff.isNegative || diff.inSeconds < 60) return 'vừa xong';
  if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
  if (diff.inHours < 24) return '${diff.inHours} giờ trước';
  if (diff.inDays == 1) return 'hôm qua';
  if (diff.inDays < 30) return '${diff.inDays} ngày trước';
  final months = diff.inDays ~/ 30;
  if (months < 12) return '$months tháng trước';
  return '${diff.inDays ~/ 365} năm trước';
}

/// Nhãn ngày tương đối cho sự kiện sắp tới so với hôm nay.
String relativeEventDayLabel(SolarDate date, SolarDate today) {
  final diff = date.differenceInDays(today);
  if (diff == 0) return 'Hôm nay';
  if (diff == 1) return 'Ngày mai';
  if (diff > 1) return 'Còn $diff ngày';
  if (diff == -1) return 'Hôm qua';
  return '${-diff} ngày trước';
}
