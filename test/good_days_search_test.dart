import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/can_chi.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_catalog.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lich_phap_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/day_detail_screen.dart';
import 'package:vietnamese_calendar_premium/features/utilities/domain/good_day_search.dart';
import 'package:vietnamese_calendar_premium/features/utilities/presentation/good_days_screen.dart';
import 'package:vietnamese_calendar_premium/features/utilities/presentation/utilities_screen.dart';

LichPhapCatalog emptyCatalog() => LichPhapCatalog.fromJsonStrings(
      sourcesJson: '{}',
      trucJson: '{}',
      tuJson: '{}',
      saoJson: '{}',
    );

Future<void> pumpGoodDays(
  WidgetTester tester, {
  required LichPhapCatalog catalog,
  List<Override> extraOverrides = const <Override>[],
}) async {
  await tester.binding.setSurfaceSize(const Size(900, 3000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...extraOverrides,
        lichPhapCatalogProvider.overrideWith((ref) async => catalog),
      ],
      child: const MaterialApp(home: GoodDaysScreen()),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late LichPhapCatalog catalog;

  setUpAll(() async {
    sqfliteFfiInit();
    catalog = await LichPhapCatalog.load();
  });

  group('Tìm ngày tốt theo việc', () {
    test('quét đúng khoảng ngày và giữ đúng yếu tố theo mục đích', () {
      const start = SolarDate(year: 2024, month: 2, day: 10);
      for (final purpose in lichPhapPurposes) {
        final results = findGoodDays(
          purpose: purpose,
          start: start,
          days: 60,
          catalog: catalog,
        );
        final expected = <String>[];
        for (var offset = 0; offset < 60; offset++) {
          final solar = start.addDays(offset);
          final info = LichPhapDayInfo.compute(solar: solar, catalog: catalog);
          final evaluation = info.purposes.firstWhere(
            (item) => item.purpose.id == purpose.id,
          );
          if (evaluation.factors.isNotEmpty) expected.add(solar.iso);
        }
        expect(
          results.map((result) => result.day.solar.iso).toSet(),
          expected.toSet(),
          reason: purpose.id,
        );
        expect(results.length, expected.length, reason: purpose.id);
        for (final result in results) {
          expect(result.evaluation.purpose.id, purpose.id);
          expect(result.evaluation.factors, isNotEmpty);
          expect(result.evaluation.verdict, isNot('khong_co_yeu_to'));
          expect(result.day.solar.compareTo(start), greaterThanOrEqualTo(0));
          expect(
            result.day.solar.compareTo(start.addDays(59)),
            lessThanOrEqualTo(0),
          );
        }
      }
    });

    test('xếp ngày thuận lên trước và giữ thứ tự ngày trong cùng nhóm', () {
      const start = SolarDate(year: 2024, month: 1, day: 1);
      final results = findGoodDays(
        purpose: lichPhapPurposes.first,
        start: start,
        days: 90,
        catalog: catalog,
      );
      expect(results.length, greaterThan(1));
      final minRank = results
          .map((result) => result.rank)
          .reduce((a, b) => a < b ? a : b);
      expect(results.first.rank, minRank);
      for (var index = 1; index < results.length; index++) {
        final previous = results[index - 1];
        final current = results[index];
        expect(previous.rank, lessThanOrEqualTo(current.rank));
        if (previous.rank == current.rank) {
          expect(previous.day.solar.compareTo(current.day.solar), lessThan(0));
        }
      }
      for (final result in results) {
        final verdict = result.evaluation.verdict;
        expect(
          result.hasPositive,
          verdict == 'thuan_loi' || verdict == 'xung_dot',
        );
        expect(
          result.hasNegative,
          verdict == 'co_yeu_to_ky' || verdict == 'xung_dot',
        );
        expect(
          result.rank,
          verdict == 'thuan_loi'
              ? 0
              : verdict == 'xung_dot'
                  ? 1
                  : 2,
        );
      }
    });

    test('kho lịch pháp không có yếu tố thì không trả về ngày nào', () {
      final results = findGoodDays(
        purpose: lichPhapPurposes.first,
        start: const SolarDate(year: 2024, month: 2, day: 10),
        days: 30,
        catalog: emptyCatalog(),
      );
      expect(results, isEmpty);
    });

    testWidgets('hiển thị mục đích, khoảng ngày, kết quả và mở chi tiết ngày',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': false,
        'notifications_enabled': false,
      });
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final today = SolarDate.fromDateTime(DateTime.now());
      await pumpGoodDays(
        tester,
        catalog: catalog,
        extraOverrides: <Override>[
          appDatabaseProvider.overrideWithValue(appDb),
        ],
      );

      expect(find.text('Tìm ngày tốt theo việc'), findsOneWidget);
      for (final purpose in lichPhapPurposes) {
        expect(find.widgetWithText(ChoiceChip, purpose.label), findsOneWidget);
      }
      expect(find.text('30 ngày'), findsOneWidget);
      expect(find.text('60 ngày'), findsOneWidget);
      expect(find.text('90 ngày'), findsOneWidget);
      expect(find.textContaining('Nguồn:'), findsOneWidget);

      final initial = findGoodDays(
        purpose: lichPhapPurposes.first,
        start: today,
        days: 30,
        catalog: catalog,
      );
      expect(initial, isNotEmpty);
      expect(
        find.textContaining(
          'Tìm thấy ${initial.length} ngày có yếu tố liên quan đến “Cưới hỏi”',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('60 ngày'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final sixty = findGoodDays(
        purpose: lichPhapPurposes.first,
        start: today,
        days: 60,
        catalog: catalog,
      );
      expect(
        find.textContaining(
          'Tìm thấy ${sixty.length} ngày có yếu tố liên quan đến “Cưới hỏi”',
        ),
        findsOneWidget,
      );

      final khaiTruongPurpose = lichPhapPurposes.firstWhere(
        (purpose) => purpose.id == 'khai_truong',
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Khai trương'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final khaiTruong = findGoodDays(
        purpose: khaiTruongPurpose,
        start: today,
        days: 60,
        catalog: catalog,
      );
      expect(khaiTruong, isNotEmpty);
      expect(
        find.textContaining(
          'Tìm thấy ${khaiTruong.length} ngày có yếu tố liên quan đến '
              '“Khai trương”',
        ),
        findsOneWidget,
      );

      final first = khaiTruong.first;
      final canChi = CanChi.forSolarDate(first.day.solar);
      final title = '${VietnamCalendarEngine.weekdayLabel(first.day.solar.weekday)}, '
          '${first.day.solar.display}';
      expect(find.text(title), findsOneWidget);
      expect(
        find.text(
          'Can Chi: ${canChi.name} • Trực: '
          '${first.day.truc?.name ?? 'Không có dữ liệu'}',
        ),
        findsWidgets,
      );
      expect(
        find.textContaining(
          'Âm lịch: ${first.day.lunar.day} '
          '${VietnamCalendarEngine.lunarMonthDisplay(first.day.lunar.month, isLeap: first.day.lunar.isLeap)}',
        ),
        findsWidgets,
      );

      await tester.tap(find.text(title));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DayDetailScreen), findsOneWidget);
      expect(find.text('Ngày ${first.day.solar.display}'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() => appDb.close());
    });

    testWidgets('trạng thái rỗng khi không có ngày nào có yếu tố đã xác minh',
        (tester) async {
      await pumpGoodDays(tester, catalog: emptyCatalog());
      expect(find.text('Không có ngày phù hợp'), findsOneWidget);
      expect(find.textContaining('Không có ngày nào trong'), findsOneWidget);
      expect(find.textContaining('Nguồn:'), findsOneWidget);
    });

    testWidgets('Tiện ích có lối vào tìm ngày tốt theo việc', (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            lichPhapCatalogProvider.overrideWith((ref) async => catalog),
          ],
          child: const MaterialApp(home: UtilitiesScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Tìm ngày tốt theo việc'), findsOneWidget);
      await tester.tap(find.text('Tìm ngày tốt theo việc'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(GoodDaysScreen), findsOneWidget);
    });
  });
}
