import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/calendar_view_mode.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/holidays.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_year_overview.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/lunar_year_screen.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/year_view.dart';
import 'package:vietnamese_calendar_premium/features/utilities/presentation/utilities_screen.dart';

class _LunarYearLauncher extends ConsumerWidget {
  const _LunarYearLauncher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedDateProvider);
    final mode = ref.watch(calendarViewModeProvider);
    final tab = ref.watch(appTabIndexProvider);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ngày chọn: ${selected.display}'),
            Text('Chế độ: ${mode.label}'),
            Text('Tab: $tab'),
            ElevatedButton(
              onPressed: () {
                ref.read(appTabIndexProvider.notifier).state = 3;
                ref.read(calendarViewModeProvider.notifier).state =
                    CalendarViewMode.year;
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (_) => const LunarYearScreen(
                      initialLunarYear: 2025,
                    ),
                  ),
                );
              },
              child: const Text('Mở lịch âm năm'),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LunarYearOverview', () {
    test('đủ tháng âm, tháng nhuận và khoảng ngày dương của năm 2025', () {
      final months = LunarYearOverview.monthsFor(2025);
      final expectedMonths = VietnamCalendarEngine.monthsInLunarYear(2025);
      expect(months.length, 13);
      expect(months.length, expectedMonths.length);
      expect(
        months.map((month) => month.lunarMonth).toList(),
        expectedMonths,
      );
      final leap = months.singleWhere((month) => month.isLeap);
      expect(leap.month, 6);
      expect(leap.name, 'Tháng Sáu nhuận');

      for (final month in months) {
        expect(
          month.start,
          VietnamCalendarEngine.lunarToSolar(month.lunarMonth),
        );
        expect(month.days, anyOf(29, 30));
        expect(
          month.days,
          VietnamCalendarEngine.daysInLunarMonth(month.lunarMonth),
        );
        expect(month.end, month.start.addDays(month.days - 1));
        expect(month.name, isNotEmpty);
        expect(month.specialDays, isNotEmpty);
        expect(
          month.specialDays.any((day) => day.label.contains('Mùng 1')),
          isTrue,
          reason: month.name,
        );
        expect(
          month.specialDays.any((day) => day.label.contains('Rằm')),
          isTrue,
          reason: month.name,
        );
        for (final day in month.specialDays) {
          expect(day.label, isNotEmpty);
          expect(day.solar.compareTo(month.start), greaterThanOrEqualTo(0));
          expect(day.solar.compareTo(month.end), lessThanOrEqualTo(0));
        }
      }
      for (var index = 1; index < months.length; index++) {
        expect(
          months[index - 1].start.compareTo(months[index].start),
          lessThan(0),
        );
      }
    });

    test('ngày đặc biệt lấy từ danh sách ngày lễ hiện có', () {
      final months = LunarYearOverview.monthsFor(2025);
      LunarYearMonth month(int number, {bool leap = false}) =>
          months.firstWhere(
            (item) => item.month == number && item.isLeap == leap,
          );
      List<String> labels(LunarYearMonth value) =>
          value.specialDays.map((day) => day.label).toList();

      expect(labels(month(1)), contains('Mùng 1 • Tết Nguyên Đán'));
      expect(labels(month(1)), contains('Rằm • Tết Nguyên tiêu'));
      expect(labels(month(3)), contains('Tết Hàn thực'));
      expect(labels(month(3)), contains('Giỗ Tổ Hùng Vương'));
      expect(labels(month(4)), contains('Rằm • Phật Đản'));
      expect(labels(month(5)), contains('Tết Đoan ngọ'));
      expect(
        labels(month(7)),
        contains('Rằm • Vu Lan - Tết Trung nguyên'),
      );
      expect(labels(month(8)), contains('Rằm • Tết Trung thu'));
      expect(labels(month(12)), contains('Tết ông Công, ông Táo'));
      expect(labels(month(12)), contains('Giao thừa'));
      expect(labels(month(6, leap: true)), <String>['Mùng 1', 'Rằm']);

      for (final value in months) {
        for (final special in value.specialDays) {
          final plain =
              special.label == 'Mùng 1' || special.label == 'Rằm';
          expect(special.isFestival, !plain, reason: special.label);
        }
      }

      final holidays = VietnamHolidays.lunarHolidaysForLunarYear(2025);
      expect(holidays, isNotEmpty);
      final tet = holidays.firstWhere(
        (holiday) => holiday.name == 'Tết Nguyên Đán',
      );
      expect(month(1).start, tet.date);
      final giaoThua = holidays.firstWhere(
        (holiday) => holiday.name == 'Giao thừa',
      );
      expect(
        month(12).specialDays
            .firstWhere((day) => day.label == 'Giao thừa')
            .solar,
        giaoThua.date,
      );
      for (var index = 1; index < holidays.length; index++) {
        expect(
          holidays[index - 1].date.compareTo(holidays[index].date),
          lessThanOrEqualTo(0),
        );
      }
      final lastHolidays = VietnamHolidays.lunarHolidaysForLunarYear(2199);
      expect(lastHolidays, isNotEmpty);
      expect(
        lastHolidays.any((holiday) => holiday.name == 'Giao thừa'),
        isTrue,
      );
    });

    test('mọi năm âm 1800–2199 dựng được tháng, kể cả dị bản tháng 11', () {
      for (final year in <int>[1800, 2020, 2023, 2034, 2129, 2199]) {
        final months = LunarYearOverview.monthsFor(year);
        expect(months.length, anyOf(12, 13), reason: 'năm $year');
        expect(
          months.map((month) => month.month).toSet(),
          <int>{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12},
          reason: 'năm $year',
        );
        expect(
          months.where((month) => month.isLeap).length,
          lessThanOrEqualTo(1),
          reason: 'năm $year',
        );
        for (var index = 0; index < months.length; index++) {
          final month = months[index];
          expect(month.days, anyOf(29, 30), reason: '${month.name} $year');
          expect(
            month.start.compareTo(month.end),
            lessThan(0),
            reason: month.name,
          );
          expect(month.specialDays, isNotEmpty);
          for (final special in month.specialDays) {
            expect(
              special.solar.compareTo(month.start),
              greaterThanOrEqualTo(0),
            );
            expect(
              special.solar.compareTo(month.end),
              lessThanOrEqualTo(0),
            );
          }
          if (index > 0) {
            expect(
              months[index - 1].start.compareTo(month.start),
              lessThan(0),
              reason: 'thứ tự tháng năm $year',
            );
          }
        }
      }
      final leap2034 = LunarYearOverview.monthsFor(
        2034,
      ).singleWhere((month) => month.isLeap);
      expect(leap2034.month, 11);
      expect(leap2034.name, 'Tháng Mười một nhuận');
      expect(leap2034.days, anyOf(29, 30));
      final leap2129 = LunarYearOverview.monthsFor(
        2129,
      ).singleWhere((month) => month.isLeap);
      expect(leap2129.month, 11);
      expect(leap2129.days, anyOf(29, 30));
    });

    test('ngoài phạm vi 1800–2199 báo lỗi', () {
      expect(() => LunarYearOverview.monthsFor(1799), throwsRangeError);
      expect(() => LunarYearOverview.monthsFor(2200), throwsRangeError);
    });
  });

  group('Màn hình Lịch âm năm', () {
    testWidgets('hiển thị năm âm, đủ tháng, tháng nhuận và ngày đặc biệt',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 4000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LunarYearScreen(initialLunarYear: 2025)),
        ),
      );
      await tester.pump();

      expect(find.text('Lịch âm năm'), findsOneWidget);
      expect(find.text('Năm âm 2025'), findsOneWidget);
      expect(find.text('Năm Ất Tỵ'), findsOneWidget);

      final months = LunarYearOverview.monthsFor(2025);
      for (final month in months) {
        expect(find.text(month.name), findsOneWidget, reason: month.name);
        expect(
          find.text(
            'Dương lịch: ${month.start.display} – ${month.end.display}'
            ' • ${month.days} ngày',
          ),
          findsOneWidget,
          reason: month.name,
        );
      }
      expect(find.text('Tháng Sáu nhuận'), findsOneWidget);
      expect(find.text('nhuận'), findsOneWidget);
      expect(find.text('Mùng 1 • Tết Nguyên Đán'), findsOneWidget);
      expect(find.text('Rằm • Tết Nguyên tiêu'), findsOneWidget);
      expect(
        find.text('Rằm • Vu Lan - Tết Trung nguyên'),
        findsOneWidget,
      );
      expect(find.text('Rằm • Tết Trung thu'), findsOneWidget);
      expect(find.text('Giao thừa'), findsOneWidget);
      expect(find.text('Rằm'), findsWidgets);
      expect(find.text('Mùng 1'), findsWidgets);
    });

    testWidgets('chuyển năm âm trước/sau và giới hạn 1800–2199',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LunarYearScreen(initialLunarYear: 2025)),
        ),
      );
      await tester.pump();

      await tester.tap(find.byTooltip('Năm âm sau'));
      await tester.pump();
      expect(find.text('Năm âm 2026'), findsOneWidget);

      await tester.tap(find.byTooltip('Năm âm trước'));
      await tester.pump();
      expect(find.text('Năm âm 2025'), findsOneWidget);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LunarYearScreen(
              key: ValueKey<int>(1800),
              initialLunarYear: 1800,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Năm âm 1800'), findsOneWidget);
      await tester.tap(find.byTooltip('Năm âm trước'));
      await tester.pump();
      expect(find.text('Năm âm 1800'), findsOneWidget);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LunarYearScreen(
              key: ValueKey<int>(2199),
              initialLunarYear: 2199,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Năm âm 2199'), findsOneWidget);
      await tester.tap(find.byTooltip('Năm âm sau'));
      await tester.pump();
      expect(find.text('Năm âm 2199'), findsOneWidget);
      expect(find.text('Tháng Giêng'), findsOneWidget);

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: LunarYearScreen(
              key: ValueKey<int>(2034),
              initialLunarYear: 2034,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Năm âm 2034'), findsOneWidget);
      expect(find.text('Tháng Mười một nhuận'), findsOneWidget);
    });

    testWidgets('chạm vào tháng mở tab Lịch ở chế độ tháng tại ngày mùng 1',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: _LunarYearLauncher()),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Mở lịch âm năm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LunarYearScreen), findsOneWidget);

      final expected = LunarYearOverview.monthsFor(2025).first;
      expect(expected.month, 1);
      expect(expected.name, 'Tháng Giêng');
      await tester.tap(find.text('Tháng Giêng'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LunarYearScreen), findsNothing);
      expect(find.text('Ngày chọn: ${expected.start.display}'), findsOneWidget);
      expect(find.text('Chế độ: Tháng'), findsOneWidget);
      expect(find.text('Tab: 0'), findsOneWidget);
    });

    testWidgets('mở được từ màn hình Năm của tab Lịch', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final year = DateTime.now().year;
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: YearView()),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Xem lịch âm năm'), findsOneWidget);
      await tester.tap(find.text('Xem lịch âm năm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LunarYearScreen), findsOneWidget);
      expect(find.text('Năm âm $year'), findsOneWidget);
    });

    testWidgets('mở được từ tab Tiện ích', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: UtilitiesScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Lịch âm năm'), findsOneWidget);
      await tester.tap(find.text('Lịch âm năm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LunarYearScreen), findsOneWidget);
    });
  });
}
