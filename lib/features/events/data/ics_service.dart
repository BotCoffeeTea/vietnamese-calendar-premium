import 'package:uuid/uuid.dart';

import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../domain/event_models.dart';
import '../domain/event_recurrence.dart';
import 'event_repository.dart';

class IcsException implements Exception {
  const IcsException(this.message);

  final String message;

  @override
  String toString() => message;
}

class IcsImportResult {
  const IcsImportResult({
    required this.added,
    required this.skipped,
    required this.errors,
  });

  final int added;
  final int skipped;
  final int errors;
}

class IcsService {
  IcsService(this._events);

  final EventRepository _events;

  Future<String> exportIcs() async {
    final events = await _events.getAll();
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Lich Viet Nam Premium//Vietnamese Calendar//VI',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
    ];
    for (final event in events) {
      lines.addAll(_exportEvent(event));
    }
    lines.add('END:VCALENDAR');
    return _foldLines(lines);
  }

  Future<IcsImportResult> importIcs(String raw) async {
    if (raw.trim().isEmpty) {
      throw const IcsException('Nội dung .ics đang trống.');
    }
    final lines = _unfold(raw);
    final hasBegin = lines.any(
      (line) => line.trim().toUpperCase() == 'BEGIN:VCALENDAR',
    );
    final hasEnd = lines.any(
      (line) => line.trim().toUpperCase() == 'END:VCALENDAR',
    );
    if (!hasBegin || !hasEnd) {
      throw const IcsException(
        'Tệp .ics không hợp lệ: thiếu BEGIN:VCALENDAR hoặc END:VCALENDAR.',
      );
    }

    final parsed = <AppEvent>[];
    var errors = 0;
    var inEvent = false;
    var eventLines = <String>[];
    for (final line in lines) {
      final upper = line.trim().toUpperCase();
      if (upper == 'BEGIN:VEVENT') {
        if (inEvent) errors++;
        inEvent = true;
        eventLines = <String>[];
        continue;
      }
      if (upper == 'END:VEVENT') {
        if (!inEvent) {
          errors++;
          continue;
        }
        inEvent = false;
        try {
          parsed.add(_parseEvent(eventLines));
        } catch (_) {
          errors++;
        }
        eventLines = <String>[];
        continue;
      }
      if (inEvent) eventLines.add(line);
    }
    if (inEvent) errors++;

    final existing = await _events.getAll();
    final existingIds = existing.map((event) => event.id).toSet();
    final existingKeys = existing.map(_duplicateKey).toSet();
    final seenIds = <String>{};
    final seenKeys = <String>{};
    final toSave = <AppEvent>[];
    var skipped = 0;
    for (final event in parsed) {
      final key = _duplicateKey(event);
      final duplicate =
          existingIds.contains(event.id) ||
          existingKeys.contains(key) ||
          seenIds.contains(event.id) ||
          seenKeys.contains(key);
      if (duplicate) {
        skipped++;
        continue;
      }
      seenIds.add(event.id);
      seenKeys.add(key);
      toSave.add(event);
    }
    if (toSave.isNotEmpty) {
      await _events.saveAll(toSave);
    }
    return IcsImportResult(
      added: toSave.length,
      skipped: skipped,
      errors: errors,
    );
  }

  List<String> _exportEvent(AppEvent event) {
    final date = _resolveDate(event);
    if (date == null) return const <String>[];
    final timeMinutes = event.timeMinutes.clamp(0, 1439).toInt();
    final start = DateTime.utc(
      date.year,
      date.month,
      date.day,
      timeMinutes ~/ 60,
      timeMinutes % 60,
    );
    final end = start.add(const Duration(hours: 1));
    final lines = <String>[
      'BEGIN:VEVENT',
      'UID:${event.id}',
      'DTSTAMP:${_formatUtc(event.updatedAt)}',
      'DTSTART:${_formatDateTime(start)}',
      'DTEND:${_formatDateTime(end)}',
      'SUMMARY:${_escapeText(event.title)}',
    ];
    if (event.description.trim().isNotEmpty) {
      lines.add('DESCRIPTION:${_escapeText(event.description)}');
    }
    lines.add('CATEGORIES:${_escapeText(event.category.label)}');
    if (event.repeatYearly) {
      if (event.calendarType == CalendarType.solar) {
        lines.add(
          'RRULE:FREQ=YEARLY;BYMONTH=${date.month};BYMONTHDAY=${date.day}',
        );
      } else {
        lines.add('RRULE:FREQ=YEARLY');
      }
    }
    lines.addAll(<String>[
      'X-LICHVIET-KIND:${event.kind.name}',
      'X-LICHVIET-CALENDAR-TYPE:${event.calendarType.name}',
      'X-LICHVIET-CATEGORY:${event.category.name}',
      'X-LICHVIET-SOURCE:${event.source.name}',
      'X-LICHVIET-REPEAT-YEARLY:${event.repeatYearly ? '1' : '0'}',
      'X-LICHVIET-LEAP-POLICY:${event.leapPolicy.name}',
      'X-LICHVIET-TIME-MINUTES:$timeMinutes',
      'X-LICHVIET-REMINDER-MINUTES:${event.reminderMinutesBefore}',
    ]);
    if (event.lunarDay != null) {
      lines.add('X-LICHVIET-LUNAR-DAY:${event.lunarDay}');
    }
    if (event.lunarMonth != null) {
      lines.add('X-LICHVIET-LUNAR-MONTH:${event.lunarMonth}');
    }
    if (event.lunarYear != null) {
      lines.add('X-LICHVIET-LUNAR-YEAR:${event.lunarYear}');
    }
    if (event.lunarLeap) {
      lines.add('X-LICHVIET-LUNAR-LEAP:1');
    }
    lines.addAll(<String>[
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'DESCRIPTION:${_escapeText('Nhắc: ${event.title}')}',
      'TRIGGER:${_formatTrigger(event.reminderMinutesBefore)}',
      'END:VALARM',
      'END:VEVENT',
    ]);
    return lines;
  }

  AppEvent _parseEvent(List<String> lines) {
    final values = <String, String>{};
    String? alarmTrigger;
    var inAlarm = false;
    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final upper = trimmed.toUpperCase();
      if (upper == 'BEGIN:VALARM') {
        inAlarm = true;
        continue;
      }
      if (upper == 'END:VALARM') {
        inAlarm = false;
        continue;
      }
      final content = _parseContentLine(trimmed);
      if (content == null) {
        throw const FormatException('Dòng .ics không hợp lệ.');
      }
      if (inAlarm) {
        if (content.name == 'TRIGGER' && alarmTrigger == null) {
          alarmTrigger = content.value;
        }
        continue;
      }
      if (content.name == 'BEGIN' || content.name == 'END') continue;
      values.putIfAbsent(content.name, () => content.value);
    }

    final summaryRaw = values['SUMMARY'];
    final title = summaryRaw == null ? '' : _unescapeText(summaryRaw).trim();
    if (title.isEmpty) {
      throw const FormatException('Thiếu SUMMARY.');
    }
    final startRaw = values['DTSTART'];
    if (startRaw == null || startRaw.trim().isEmpty) {
      throw const FormatException('Thiếu DTSTART.');
    }
    final start = _parseDateTime(startRaw);
    if (start == null) {
      throw const FormatException('DTSTART không hợp lệ.');
    }
    final uidRaw = values['UID'];
    final uid = uidRaw == null ? '' : _unescapeText(uidRaw).trim();
    final id = uid.isEmpty ? const Uuid().v4() : uid;
    final kind = _enumByName(
      EventKind.values,
      values['X-LICHVIET-KIND'],
      EventKind.other,
    );
    final category = _enumByName(
      EventCategory.values,
      values['X-LICHVIET-CATEGORY'],
      EventCategory.other,
    );
    final leapPolicy = _enumByName(
      LeapPolicy.values,
      values['X-LICHVIET-LEAP-POLICY'],
      LeapPolicy.regular,
    );
    final calendarType = _enumByName(
      CalendarType.values,
      values['X-LICHVIET-CALENDAR-TYPE'],
      CalendarType.solar,
    );
    final source = _enumByName(
      EventSource.values,
      values['X-LICHVIET-SOURCE'],
      kind.isPersonal ? EventSource.personal : EventSource.calendar,
    );
    final rrule = values['RRULE'] ?? '';
    var repeatYearly = rrule.toUpperCase().contains('FREQ=YEARLY');
    final repeatCustom = values['X-LICHVIET-REPEAT-YEARLY']?.trim();
    if (repeatCustom != null) {
      repeatYearly =
          repeatCustom == '1' || repeatCustom.toLowerCase() == 'true';
    }
    final timeCustom = int.tryParse(
      values['X-LICHVIET-TIME-MINUTES']?.trim() ?? '',
    );
    final timeMinutes =
        timeCustom != null && timeCustom >= 0 && timeCustom <= 1439
            ? timeCustom
            : start.timeMinutes;
    final reminderCustom = int.tryParse(
      values['X-LICHVIET-REMINDER-MINUTES']?.trim() ?? '',
    );
    var reminderMinutes =
        alarmTrigger == null
            ? (reminderCustom != null && reminderCustom >= 0
                ? reminderCustom
                : 0)
            : _parseTriggerMinutes(alarmTrigger);
    if (reminderMinutes < 0) reminderMinutes = 0;
    final descriptionRaw = values['DESCRIPTION'];
    final description =
        descriptionRaw == null ? '' : _unescapeText(descriptionRaw);
    final now = DateTime.now();

    if (calendarType == CalendarType.lunar) {
      final lunarDay = int.tryParse(
        values['X-LICHVIET-LUNAR-DAY']?.trim() ?? '',
      );
      final lunarMonth = int.tryParse(
        values['X-LICHVIET-LUNAR-MONTH']?.trim() ?? '',
      );
      final lunarYear = int.tryParse(
        values['X-LICHVIET-LUNAR-YEAR']?.trim() ?? '',
      );
      if (lunarDay == null ||
          lunarMonth == null ||
          lunarYear == null ||
          lunarDay < 1 ||
          lunarDay > 30 ||
          lunarMonth < 1 ||
          lunarMonth > 12 ||
          lunarYear < VietnamCalendarEngine.minYear ||
          lunarYear > VietnamCalendarEngine.maxYear) {
        throw const FormatException('Ngày âm lịch không hợp lệ.');
      }
      final lunarLeap = values['X-LICHVIET-LUNAR-LEAP']?.trim() == '1';
      SolarDate solar;
      try {
        solar = VietnamCalendarEngine.lunarToSolar(
          LunarDate(
            day: lunarDay,
            month: lunarMonth,
            year: lunarYear,
            isLeap: lunarLeap,
          ),
        );
      } on ArgumentError {
        throw const FormatException('Ngày âm lịch không hợp lệ.');
      }
      return AppEvent(
        id: id,
        title: title,
        description: description,
        kind: kind,
        calendarType: CalendarType.lunar,
        solarDate: solar,
        lunarDay: lunarDay,
        lunarMonth: lunarMonth,
        lunarYear: lunarYear,
        lunarLeap: lunarLeap,
        repeatYearly: repeatYearly,
        leapPolicy: leapPolicy,
        category: category,
        reminderMinutesBefore: reminderMinutes,
        timeMinutes: timeMinutes,
        createdAt: now,
        updatedAt: now,
        source: source,
      );
    }

    if (!VietnamCalendarEngine.isSupportedSolarDate(start.date)) {
      throw const FormatException('Ngày dương lịch ngoài phạm vi hỗ trợ.');
    }
    return AppEvent(
      id: id,
      title: title,
      description: description,
      kind: kind,
      calendarType: CalendarType.solar,
      solarDate: start.date,
      repeatYearly: repeatYearly,
      leapPolicy: leapPolicy,
      category: category,
      reminderMinutesBefore: reminderMinutes,
      timeMinutes: timeMinutes,
      createdAt: now,
      updatedAt: now,
      source: source,
    );
  }

  SolarDate? _resolveDate(AppEvent event) {
    if (event.calendarType == CalendarType.solar) return event.solarDate;
    final lunar = event.lunarDate;
    if (lunar != null) {
      try {
        return VietnamCalendarEngine.lunarToSolar(lunar);
      } on ArgumentError {
        // Dùng ngày dương đã lưu nếu có.
      }
    }
    if (event.solarDate != null) return event.solarDate;
    return EventRecurrence.nextOccurrence(
      event,
      SolarDate.fromDateTime(DateTime.now()),
    );
  }

  String _duplicateKey(AppEvent event) {
    final title = event.title.trim().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    final date = _resolveDate(event)?.iso ?? _lunarKey(event);
    return '$title|$date';
  }

  String _lunarKey(AppEvent event) {
    if (event.lunarDay == null || event.lunarMonth == null) return '';
    return 'lunar:${event.lunarYear ?? ''}-${event.lunarMonth}-'
        '${event.lunarDay}${event.lunarLeap ? 'N' : ''}';
  }

  T _enumByName<T extends Enum>(List<T> values, String? raw, T fallback) {
    final needle = raw?.trim();
    if (needle == null || needle.isEmpty) return fallback;
    for (final value in values) {
      if (value.name == needle) return value;
    }
    return fallback;
  }

  List<String> _unfold(String raw) {
    final normalized = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = <String>[];
    for (final line in normalized.split('\n')) {
      if ((line.startsWith(' ') || line.startsWith('\t')) && lines.isNotEmpty) {
        lines[lines.length - 1] = lines.last + line.substring(1);
      } else {
        lines.add(line);
      }
    }
    return lines;
  }

  _ContentLine? _parseContentLine(String line) {
    final colon = line.indexOf(':');
    if (colon <= 0) return null;
    final head = line.substring(0, colon);
    final segments = head.split(';');
    final name = segments.first.trim().toUpperCase();
    if (name.isEmpty) return null;
    final params = <String, String>{};
    for (final segment in segments.skip(1)) {
      final eq = segment.indexOf('=');
      if (eq <= 0) continue;
      params[segment.substring(0, eq).toUpperCase()] = segment
          .substring(eq + 1)
          .replaceAll('"', '');
    }
    return _ContentLine(
      name: name,
      params: params,
      value: line.substring(colon + 1),
    );
  }

  _ParsedDateTime? _parseDateTime(String raw) {
    final value = raw.trim().replaceAll('"', '');
    final match = RegExp(
      r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$',
    ).firstMatch(value);
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (!SolarDate.isValidDate(year, month, day)) return null;
    final hourRaw = match.group(4);
    if (hourRaw == null) {
      return _ParsedDateTime(
        SolarDate(year: year, month: month, day: day),
        480,
      );
    }
    final hour = int.parse(hourRaw);
    final minute = int.parse(match.group(5)!);
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    if (match.group(7) == 'Z') {
      final local = DateTime.utc(year, month, day, hour, minute).toLocal();
      if (!SolarDate.isValidDate(local.year, local.month, local.day)) {
        return null;
      }
      return _ParsedDateTime(
        SolarDate(year: local.year, month: local.month, day: local.day),
        local.hour * 60 + local.minute,
      );
    }
    return _ParsedDateTime(
      SolarDate(year: year, month: month, day: day),
      hour * 60 + minute,
    );
  }

  int _parseTriggerMinutes(String raw) {
    final value = raw.trim().replaceAll('"', '');
    final match = RegExp(
      r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return 0;
    final weeks = int.tryParse(match.group(2) ?? '') ?? 0;
    final days = int.tryParse(match.group(3) ?? '') ?? 0;
    final hours = int.tryParse(match.group(4) ?? '') ?? 0;
    final minutes = int.tryParse(match.group(5) ?? '') ?? 0;
    final seconds = int.tryParse(match.group(6) ?? '') ?? 0;
    final total =
        weeks * 7 * 24 * 60 +
        days * 24 * 60 +
        hours * 60 +
        minutes +
        seconds ~/ 60;
    if (match.group(1) == '-') return total;
    return 0;
  }

  String _formatTrigger(int minutes) {
    if (minutes <= 0) return 'PT0M';
    return '-PT${minutes}M';
  }

  String _formatDateTime(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final second = value.second.toString().padLeft(2, '0');
    return '$year$month${day}T$hour$minute$second';
  }

  String _formatUtc(DateTime value) {
    final utc = value.toUtc();
    return '${_formatDateTime(utc)}Z';
  }

  String _escapeText(String value) {
    return value
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\\', '\\\\')
        .replaceAll('\n', '\\n')
        .replaceAll(',', '\\,')
        .replaceAll(';', '\\;');
  }

  String _unescapeText(String value) {
    final out = StringBuffer();
    for (var index = 0; index < value.length; index++) {
      final char = value[index];
      if (char != '\\' || index + 1 >= value.length) {
        out.write(char);
        continue;
      }
      index++;
      final next = value[index];
      switch (next) {
        case 'n':
        case 'N':
          out.write('\n');
          break;
        case ',':
          out.write(',');
          break;
        case ';':
          out.write(';');
          break;
        case ':':
          out.write(':');
          break;
        default:
          out.write(next);
          break;
      }
    }
    return out.toString();
  }

  String _foldLines(List<String> lines) {
    final folded = <String>[];
    for (final line in lines) {
      if (line.length <= 74) {
        folded.add(line);
        continue;
      }
      var start = 0;
      var first = true;
      while (start < line.length) {
        final size = first ? 74 : 73;
        final end = (start + size).clamp(0, line.length);
        final chunk = line.substring(start, end);
        folded.add(first ? chunk : ' $chunk');
        start = end;
        first = false;
      }
    }
    return '${folded.join('\r\n')}\r\n';
  }
}

class _ContentLine {
  const _ContentLine({
    required this.name,
    required this.params,
    required this.value,
  });

  final String name;
  final Map<String, String> params;
  final String value;
}

class _ParsedDateTime {
  const _ParsedDateTime(this.date, this.timeMinutes);

  final SolarDate date;
  final int timeMinutes;
}
