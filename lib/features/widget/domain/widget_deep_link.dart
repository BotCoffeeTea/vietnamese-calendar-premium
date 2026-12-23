import '../../calendar/domain/solar_date.dart';

enum WidgetDeepLinkKind { day, events, month, preview }

/// Đích deep link từ widget màn hình chính vào ứng dụng.
class WidgetDeepLink {
  const WidgetDeepLink({
    required this.kind,
    this.date,
    this.year,
    this.month,
  });

  final WidgetDeepLinkKind kind;
  final SolarDate? date;
  final int? year;
  final int? month;

  /// Hỗ trợ `lichviet://widget/day/2025-03-10`,
  /// `lichviet://widget/events`, `lichviet://widget/month/2025-03` và
  /// `lichviet://widget/preview` (kể cả đường dẫn `/widget/...`).
  static WidgetDeepLink? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    var value = raw.trim();
    if (value.startsWith('/')) {
      value = 'lichviet://widget$value';
    }
    final uri = Uri.tryParse(value);
    if (uri == null) return null;
    if (uri.scheme.isNotEmpty && uri.scheme != 'lichviet') return null;
    final segments = <String>[
      if (uri.host.isNotEmpty && uri.host != 'widget') uri.host,
      ...uri.pathSegments,
    ].where((segment) => segment.isNotEmpty).toList(growable: false);
    if (segments.isEmpty) return null;
    // Nếu đường dẫn dạng /widget/... thì bỏ tiền tố widget trùng lặp.
    final start = segments.first == 'widget' ? 1 : 0;
    if (segments.length <= start) return null;
    final action = segments[start];
    if (action == 'events') {
      return const WidgetDeepLink(kind: WidgetDeepLinkKind.events);
    }
    if (action == 'preview') {
      return const WidgetDeepLink(kind: WidgetDeepLinkKind.preview);
    }
    if (action == 'day' && segments.length > start + 1) {
      final date = _parseDate(segments[start + 1]);
      if (date == null) return null;
      return WidgetDeepLink(kind: WidgetDeepLinkKind.day, date: date);
    }
    if (action == 'month' && segments.length > start + 1) {
      final parts = segments[start + 1].split('-');
      if (parts.length != 2) return null;
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      if (year == null || month == null) return null;
      if (year < SolarDate.minYear || year > SolarDate.maxYear) return null;
      if (month < 1 || month > 12) return null;
      final date = SolarDate(year: year, month: month, day: 1);
      return WidgetDeepLink(
        kind: WidgetDeepLinkKind.month,
        date: date,
        year: year,
        month: month,
      );
    }
    return null;
  }

  static SolarDate? _parseDate(String value) {
    final parts = value.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (year < SolarDate.minYear || year > SolarDate.maxYear) return null;
    if (!SolarDate.isValidDate(year, month, day)) return null;
    return SolarDate(year: year, month: month, day: day);
  }
}
