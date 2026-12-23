import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:vietnamese_calendar_premium/core/database/app_database.dart';
import 'package:vietnamese_calendar_premium/core/providers.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/lunar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/solar_date.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/today_overview.dart';
import 'package:vietnamese_calendar_premium/features/calendar/domain/vietnam_calendar_engine.dart';
import 'package:vietnamese_calendar_premium/features/calendar/presentation/today_overview_screen.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_models.dart';
import 'package:vietnamese_calendar_premium/features/events/domain/event_occurrence.dart';
import 'package:vietnamese_calendar_premium/features/notes/domain/note_item.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/data/prayer_library.dart';
import 'package:vietnamese_calendar_premium/features/prayer_library/domain/prayer_article.dart';
import 'package:vietnamese_calendar_premium/features/weather/domain/weather_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  test(
    'tổng quan hôm nay: ngày âm dương, Can Chi, tiết khí, Trực, giờ hoàng đạo, hướng và văn khấn gợi ý',
    () async {
      final prayers = await PrayerLibrary.load();
      final now = DateTime(2024, 2, 10, 10, 30);
      final snapshot = TodayOverviewSnapshot.build(
        now: now,
        prayers: prayers,
      );
      expect(
        snapshot.date,
        const SolarDate(year: 2024, month: 2, day: 10),
      );
      expect(snapshot.lunar.day, 1);
      expect(snapshot.lunar.month, 1);
      expect(snapshot.almanac.dayCanChi.name, isNotEmpty);
      expect(snapshot.almanac.monthCanChiLabel, isNotEmpty);
      expect(snapshot.almanac.yearCanChi.name, isNotEmpty);
      expect(snapshot.almanac.truc.name, isNotEmpty);
      expect(snapshot.solarTermLabel, isNotEmpty);
      expect(snapshot.auspiciousHourLabel, isNotNull);
      expect(snapshot.auspiciousHourLabel, isNotEmpty);
      expect(snapshot.suggestedPrayer, isNotNull);
      expect(snapshot.suggestedPrayer!.title.toLowerCase(), contains('tết'));
    },
  );

  test('giờ hoàng đạo gần nhất và nhãn thời gian tương đối', () {
    const date = SolarDate(year: 2024, month: 2, day: 10);
    final almanac = VietnamCalendarEngine.almanacFor(date);
    final label = nextAuspiciousHourLabel(
      now: DateTime(2024, 2, 10, 12, 0),
      almanac: almanac,
    );
    expect(label, isNotNull);
    expect(label, isNotEmpty);
    expect(
      nextAuspiciousHourLabel(
        now: DateTime(2024, 2, 10, 0, 30),
        almanac: almanac,
      ),
      isNotEmpty,
    );

    final today = SolarDate.fromYmd(2024, 2, 10);
    expect(
      relativeEventDayLabel(SolarDate.fromYmd(2024, 2, 10), today),
      'Hôm nay',
    );
    expect(
      relativeEventDayLabel(SolarDate.fromYmd(2024, 2, 11), today),
      'Ngày mai',
    );
    expect(
      relativeEventDayLabel(SolarDate.fromYmd(2024, 2, 15), today),
      'Còn 5 ngày',
    );
    final now = DateTime(2024, 2, 10, 12);
    expect(
      relativeTimeLabel(now.subtract(const Duration(minutes: 5)), now),
      '5 phút trước',
    );
    expect(
      relativeTimeLabel(now.subtract(const Duration(days: 1)), now),
      'hôm qua',
    );
  });

  test('gợi ý bài văn khấn theo ngày âm', () async {
    final prayers = await PrayerLibrary.load();
    expect(
      suggestPrayerArticle(
        prayers,
        const LunarDate(day: 1, month: 1, year: 2024),
      )!
          .title
          .toLowerCase(),
      contains('tết'),
    );
    expect(
      suggestPrayerArticle(
        prayers,
        const LunarDate(day: 15, month: 7, year: 2024),
      )!
          .title
          .toLowerCase(),
      contains('rằm tháng bảy'),
    );
    expect(
      suggestPrayerArticle(
        prayers,
        const LunarDate(day: 1, month: 2, year: 2024),
      )!
          .title
          .toLowerCase(),
      contains('mùng một'),
    );
  });

  testWidgets(
    'màn hình tổng quan hiển thị ngày, giờ tốt, hướng, thời tiết và trạng thái rỗng',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues(<String, Object>{
        'theme_mode': 'light',
        'font_scale': 1.0,
        'weather_enabled': true,
        'notifications_enabled': false,
      });
      final appDb = AppDatabase(
        databasePath: ':memory:',
        databaseFactoryOverride: databaseFactoryFfi,
      );
      final weather = WeatherData(
        locationName: 'Hà Nội',
        latitude: 21.0278,
        longitude: 105.8342,
        fetchedAt: DateTime(2024, 2, 10, 8),
        current: const CurrentWeather(
          temperatureC: 25,
          feelsLikeC: 26,
          humidityPercent: 60,
          windSpeedKmh: 8,
          weatherCode: 0,
        ),
        daily: const <DailyForecast>[],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            appDatabaseProvider.overrideWithValue(appDb),
            eventsProvider.overrideWith((ref) async => const <AppEvent>[]),
            upcomingEventsProvider.overrideWith(
              (ref) async => const <EventOccurrence>[],
            ),
            notesProvider.overrideWith(
              (ref) async => const <NoteItem>[],
            ),
            prayerLibraryProvider.overrideWith(
              (ref) async => const <PrayerArticle>[],
            ),
            weatherProvider.overrideWith((ref) async => weather),
          ],
          child: const MaterialApp(home: TodayOverviewScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Tổng quan hôm nay'), findsOneWidget);
      expect(find.text('Giờ hoàng đạo gần nhất'), findsOneWidget);
      expect(find.text('Hướng Tài Thần'), findsOneWidget);
      expect(find.text('Hướng Hỷ Thần'), findsOneWidget);
      expect(find.textContaining('Tiết khí'), findsWidgets);
      expect(find.textContaining('Trực ngày'), findsOneWidget);
      expect(find.textContaining('Thời tiết hôm nay'), findsOneWidget);
      expect(find.textContaining('Chưa có sự kiện sắp tới.'), findsOneWidget);
      expect(
        find.text('Chưa có ngày quan trọng sắp tới để đếm ngược.'),
        findsOneWidget,
      );
      expect(find.textContaining('Chưa có ghi chú.'), findsOneWidget);
      expect(find.textContaining('Chưa có bài văn khấn'), findsOneWidget);
      expect(find.text('Làm mới'), findsOneWidget);
      expect(find.text('Về Lịch'), findsOneWidget);
      await appDb.close();
    },
  );
}
