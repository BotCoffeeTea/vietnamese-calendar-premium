import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/calendar/domain/calendar_view_mode.dart';
import '../../features/calendar/domain/lich_phap_catalog.dart';
import '../../features/calendar/domain/lich_phap_engine.dart';
import '../../features/calendar/domain/solar_date.dart';
import '../../features/calendar/domain/xuat_hanh.dart';

final selectedDateProvider = StateProvider<SolarDate>((ref) => _today());

/// Tab đang chọn trong thanh điều hướng chính (0 = Lịch, 3 = Tiện ích).
final appTabIndexProvider = StateProvider<int>((ref) => 0);

final lichPhapCatalogProvider = FutureProvider<LichPhapCatalog>((ref) {
  return LichPhapCatalog.load();
});

final lichPhapDayProvider = FutureProvider.family<LichPhapDayInfo, SolarDate>((
  ref,
  date,
) async {
  final catalog = await ref.watch(lichPhapCatalogProvider.future);
  return LichPhapDayInfo.compute(solar: date, catalog: catalog);
});

final xuatHanhCatalogProvider = FutureProvider<XuatHanhCatalog>((ref) async {
  return XuatHanhCatalog.load();
});

final calendarViewModeProvider = StateProvider<CalendarViewMode>(
  (ref) => CalendarViewMode.month,
);

SolarDate _today() => SolarDate.fromDateTime(DateTime.now());
