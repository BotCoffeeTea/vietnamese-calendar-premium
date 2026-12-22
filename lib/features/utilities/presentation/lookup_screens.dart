import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/picker_field.dart';
import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/can_chi.dart';
import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../../calendar/presentation/day_detail_content.dart';
import '../../calendar/presentation/day_detail_screen.dart';
import '../../events/domain/event_models.dart';
import '../../events/presentation/event_editor_screen.dart';

class CanChiLookupScreen extends StatefulWidget {
  const CanChiLookupScreen({super.key});

  @override
  State<CanChiLookupScreen> createState() => _CanChiLookupScreenState();
}

class _CanChiLookupScreenState extends State<CanChiLookupScreen> {
  SolarDate _solarDate = SolarDate.fromDateTime(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lunar = VietnamCalendarEngine.solarToLunar(_solarDate);
    final almanac = VietnamCalendarEngine.almanacFor(_solarDate);

    return Scaffold(
      appBar: AppBar(title: const Text('Tra cứu Can Chi')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            PickerField(
              icon: Icons.calendar_month_rounded,
              label: 'Chọn ngày dương lịch',
              value:
                  '${_solarDate.display} (${VietnamCalendarEngine.weekdayLabel(_solarDate.weekday)})',
              onTap: _pickDate,
            ),
            const SizedBox(height: 16),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Can Chi theo ngày đã chọn',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  _ResultRow(label: 'Ngày', value: almanac.dayCanChi.name),
                  _ResultRow(label: 'Tháng', value: almanac.monthCanChiLabel),
                  _ResultRow(label: 'Năm', value: almanac.yearCanChi.name),
                  const SizedBox(height: 10),
                  Text(
                    'Âm lịch: ${lunar.display}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => DayDetailScreen(date: _solarDate),
                        ),
                      );
                    },
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Xem chi tiết ngày'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Can Chi được tính theo công thức truyền thống: Can tháng theo năm '
              'âm, Chi tháng lấy tháng 11 là Tý; Can Chi ngày theo chu kỳ 60 ngày.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _solarDate.toDateTime(),
      firstDate: DateTime(1800, 1, 1),
      lastDate: DateTime(2199, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày dương lịch',
    );
    if (picked != null) {
      setState(() => _solarDate = SolarDate.fromDateTime(picked));
    }
  }
}

class SolarTermsScreen extends StatefulWidget {
  const SolarTermsScreen({super.key});

  @override
  State<SolarTermsScreen> createState() => _SolarTermsScreenState();
}

class _SolarTermsScreenState extends State<SolarTermsScreen> {
  int _year = DateTime.now().year.clamp(1800, 2199).toInt();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final terms = VietnamCalendarEngine.solarTermsForYear(_year);
    return Scaffold(
      appBar: AppBar(title: const Text('Tra cứu tiết khí')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Năm trước',
                  onPressed:
                      _year > 1800 ? () => setState(() => _year--) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    'Năm $_year',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Năm sau',
                  onPressed:
                      _year < 2199 ? () => setState(() => _year++) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (final occurrence in terms)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 64,
                            child: Text(
                              '${occurrence.date.day.toString().padLeft(2, '0')}/'
                              '${occurrence.date.month.toString().padLeft(2, '0')}',
                              style: theme.textTheme.labelLarge,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              occurrence.term.label,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  occurrence.term.isMajor
                                      ? theme.colorScheme.primaryContainer
                                      : theme.colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              occurrence.term.isMajor
                                  ? 'Trung khí'
                                  : 'Tiết khí',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color:
                                    occurrence.term.isMajor
                                        ? theme.colorScheme.onPrimaryContainer
                                        : theme
                                            .colorScheme
                                            .onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Ngày tiết khí được xác định theo ngày địa phương (UTC+7) chứa thời '
              'điểm mặt trời đi qua kinh độ tương ứng, dựa trên thuật toán thiên '
              'văn gần đúng. Có thể lệch ngày trong trường hợp sát nửa đêm; '
              'không dùng cho tính toán thiên văn chuyên nghiệp.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AlmanacLookupScreen extends ConsumerStatefulWidget {
  const AlmanacLookupScreen({super.key});

  @override
  ConsumerState<AlmanacLookupScreen> createState() =>
      _AlmanacLookupScreenState();
}

class _AlmanacLookupScreenState extends ConsumerState<AlmanacLookupScreen> {
  SolarDate _solarDate = SolarDate.fromDateTime(DateTime.now());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tra cứu ngày tốt/xấu')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PickerField(
                icon: Icons.calendar_month_rounded,
                label: 'Chọn ngày cần xem',
                value:
                    '${_solarDate.display} (${VietnamCalendarEngine.weekdayLabel(_solarDate.weekday)})',
                onTap: _pickDate,
              ),
              const SizedBox(height: 16),
              DayDetailContent(
                date: _solarDate,
                onAddEvent: () => _openEditor(),
                onEditEvent: (event) => _openEditor(existing: event),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _solarDate.toDateTime(),
      firstDate: DateTime(1800, 1, 1),
      lastDate: DateTime(2199, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày cần xem',
    );
    if (picked != null) {
      setState(() => _solarDate = SolarDate.fromDateTime(picked));
    }
  }

  Future<void> _openEditor({AppEvent? existing}) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder:
            (_) => EventEditorScreen(event: existing, initialDate: _solarDate),
      ),
    );
    if (result == true) {
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
    }
  }
}

class BirthLookupScreen extends StatefulWidget {
  const BirthLookupScreen({super.key});

  @override
  State<BirthLookupScreen> createState() => _BirthLookupScreenState();
}

class _BirthLookupScreenState extends State<BirthLookupScreen> {
  SolarDate _birthDate = SolarDate.fromDateTime(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lunar = VietnamCalendarEngine.solarToLunar(_birthDate);
    final birthCanChi = CanChi.forLunarYear(lunar.year);
    final today = SolarDate.fromDateTime(DateTime.now());
    final currentLunarYear = VietnamCalendarEngine.solarToLunar(today).year;
    final age = currentLunarYear - lunar.year + 1;
    final nextBirthday = _nextLunarBirthday(lunar, currentLunarYear);

    return Scaffold(
      appBar: AppBar(title: const Text('Tuổi & ngày sinh âm lịch')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            PickerField(
              icon: Icons.cake_outlined,
              label: 'Ngày sinh dương lịch',
              value:
                  '${_birthDate.display} (${VietnamCalendarEngine.weekdayLabel(_birthDate.weekday)})',
              onTap: _pickDate,
            ),
            const SizedBox(height: 16),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thông tin ngày sinh',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  _ResultRow(
                    label: 'Âm lịch',
                    value:
                        '${lunar.day} ${VietnamCalendarEngine.lunarMonthDisplay(lunar.month, isLeap: lunar.isLeap)} năm ${lunar.year}',
                  ),
                  _ResultRow(
                    label: 'Năm sinh Can Chi',
                    value: birthCanChi.name,
                  ),
                  _ResultRow(label: 'Con giáp', value: birthCanChi.chi),
                  _ResultRow(
                    label: 'Tháng sinh Can Chi',
                    value:
                        '${CanChi.forLunarMonth(lunarYear: lunar.year, lunarMonth: lunar.month).name}${lunar.isLeap ? ' nhuận' : ''}',
                  ),
                  _ResultRow(
                    label: 'Ngày sinh Can Chi',
                    value: CanChi.forSolarDate(_birthDate).name,
                  ),
                  _ResultRow(label: 'Tuổi âm (ước tính)', value: '$age tuổi'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sinh nhật âm lịch sắp tới',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (nextBirthday != null)
                    Text(
                      '${nextBirthday.display} (${VietnamCalendarEngine.weekdayLabel(nextBirthday.weekday)})',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else
                    Text(
                      'Không tính được ngày sinh nhật trong phạm vi lịch.',
                      style: theme.textTheme.bodyMedium,
                    ),
                  const SizedBox(height: 6),
                  Text(
                    'Tính theo tháng thường; nếu bạn sinh vào tháng nhuận hoặc ngày '
                    '30 mà tháng chỉ có 29 ngày, hãy kiểm tra lại theo gia đình.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Thông tin tuổi và con giáp chỉ mang tính tham khảo theo lịch truyền '
              'thống, không phải dự đoán vận mệnh.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  SolarDate? _nextLunarBirthday(LunarDate birthLunar, int currentLunarYear) {
    for (var year = currentLunarYear; year <= 2199; year++) {
      try {
        final candidate = VietnamCalendarEngine.lunarToSolar(
          LunarDate(
            day: birthLunar.day,
            month: birthLunar.month,
            year: year,
            isLeap: false,
          ),
        );
        if (candidate.compareTo(SolarDate.fromDateTime(DateTime.now())) >= 0) {
          return candidate;
        }
      } catch (_) {
        // Ngày sinh không tồn tại trong tháng của năm đó; thử năm tiếp theo.
      }
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate.toDateTime(),
      firstDate: DateTime(1900, 1, 1),
      lastDate: DateTime(2199, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày sinh dương lịch',
    );
    if (picked != null) {
      setState(() => _birthDate = SolarDate.fromDateTime(picked));
    }
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 128,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
