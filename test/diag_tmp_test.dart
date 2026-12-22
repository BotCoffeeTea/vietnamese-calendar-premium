import 'package:flutter_test/flutter_test.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('diag leap month spans', () {
    final lines = <String>[];
    for (var year = 1800; year <= 2199; year++) {
      final months = VietnamCalendarEngine.monthsInLunarYear(year);
      for (final month in months) {
        try {
          VietnamCalendarEngine.lunarToSolar(month);
          VietnamCalendarEngine.daysInLunarMonth(month);
        } catch (error) {
          lines.add(
            'ERR year=$year month=${month.month} leap=${month.isLeap} '
            'err=$error',
          );
          final seen = <String>{};
          var date = SolarDate(year: year, month: 1, day: 1);
          for (var i = 0; i < 420; i++) {
            final lunar = VietnamCalendarEngine.solarToLunar(date);
            seen.add('${lunar.month}${lunar.isLeap ? 'L' : ''}');
            date = date.addDays(1);
          }
          lines.add('  seen=${seen.join(',')}');
        }
      }
    }
    // ignore: avoid_print
    print('DIAG lines=${lines.length}');
    for (final line in lines) {
      // ignore: avoid_print
      print('DIAG $line');
    }
  });
}
