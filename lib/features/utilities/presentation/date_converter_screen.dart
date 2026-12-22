import 'package:flutter/material.dart';

import '../../../core/widgets/picker_field.dart';
import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/can_chi.dart';
import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../../calendar/presentation/day_detail_screen.dart';

class DateConverterScreen extends StatefulWidget {
  const DateConverterScreen({super.key});

  @override
  State<DateConverterScreen> createState() => _DateConverterScreenState();
}

class _DateConverterScreenState extends State<DateConverterScreen> {
  final TextEditingController _lunarYearController = TextEditingController();

  bool _solarToLunar = true;
  SolarDate _solar = SolarDate.fromDateTime(DateTime.now());
  int _lunarDay = 1;
  int _lunarMonth = 1;
  int? _lunarYear;
  bool _lunarLeap = false;

  @override
  void initState() {
    super.initState();
    final lunar = VietnamCalendarEngine.solarToLunar(_solar);
    _lunarDay = lunar.day;
    _lunarMonth = lunar.month;
    _lunarYear = lunar.year;
    _lunarLeap = lunar.isLeap;
    _lunarYearController.text = '${lunar.year}';
  }

  @override
  void dispose() {
    _lunarYearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Đổi âm dương')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const <ButtonSegment<bool>>[
                ButtonSegment<bool>(
                  value: true,
                  label: Text('Dương → Âm'),
                  icon: Icon(Icons.wb_sunny_outlined),
                ),
                ButtonSegment<bool>(
                  value: false,
                  label: Text('Âm → Dương'),
                  icon: Icon(Icons.nightlight_outlined),
                ),
              ],
              selected: <bool>{_solarToLunar},
              onSelectionChanged: (values) {
                setState(() {
                  _solarToLunar = values.first;
                  if (!_solarToLunar) {
                    final lunar = VietnamCalendarEngine.solarToLunar(_solar);
                    _lunarDay = lunar.day;
                    _lunarMonth = lunar.month;
                    _lunarYear = lunar.year;
                    _lunarLeap = lunar.isLeap;
                    _lunarYearController.text = '${lunar.year}';
                  }
                });
              },
            ),
            const SizedBox(height: 18),
            if (_solarToLunar)
              _buildSolarInput(theme)
            else
              _buildLunarInput(theme),
          ],
        ),
      ),
    );
  }

  Widget _buildSolarInput(ThemeData theme) {
    final lunar = VietnamCalendarEngine.solarToLunar(_solar);
    final leapMonth = _leapMonthOfLunarYear(lunar.year);
    final days = VietnamCalendarEngine.daysInLunarMonth(lunar);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PickerField(
          icon: Icons.calendar_month_rounded,
          label: 'Ngày dương lịch',
          value:
              '${_solar.display} (${VietnamCalendarEngine.weekdayLabel(_solar.weekday)})',
          onTap: _pickSolarDate,
        ),
        const SizedBox(height: 16),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kết quả âm lịch', style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              Text(
                lunar.display,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${lunar.day} ${VietnamCalendarEngine.lunarMonthDisplay(lunar.month, isLeap: lunar.isLeap)} năm ${lunar.year}',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _InfoChip(label: 'Ngày ${CanChi.forSolarDate(_solar).name}'),
                  _InfoChip(
                    label:
                        'Tháng ${CanChi.forLunarMonth(lunarYear: lunar.year, lunarMonth: lunar.month).name}${lunar.isLeap ? ' nhuận' : ''}',
                  ),
                  _InfoChip(
                    label: 'Năm ${CanChi.forLunarYear(lunar.year).name}',
                  ),
                  _InfoChip(label: 'Tháng có $days ngày'),
                  if (leapMonth != null)
                    _InfoChip(
                      label: 'Năm ${lunar.year} nhuận tháng $leapMonth',
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => DayDetailScreen(date: _solar),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Xem lịch vạn niên ngày này'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLunarInput(ThemeData theme) {
    final maxDay = _lunarMonthLength();
    final effectiveDay = _lunarDay.clamp(1, maxDay).toInt();
    SolarDate? solar;
    String? error;
    final year = _lunarYear;
    if (year == null) {
      error = 'Vui lòng nhập năm âm lịch hợp lệ (1800–2199).';
    } else {
      try {
        solar = VietnamCalendarEngine.lunarToSolar(
          LunarDate(
            day: effectiveDay,
            month: _lunarMonth,
            year: year,
            isLeap: _lunarLeap,
          ),
        );
      } catch (exception) {
        error =
            exception is ArgumentError
                ? (exception.message ?? 'Ngày âm lịch không hợp lệ.')
                : 'Ngày âm lịch không hợp lệ.';
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                value: effectiveDay,
                decoration: const InputDecoration(labelText: 'Ngày âm'),
                items: List<int>.generate(maxDay, (index) => index + 1)
                    .map(
                      (day) => DropdownMenuItem<int>(
                        value: day,
                        child: Text('$day'),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) setState(() => _lunarDay = value);
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<int>(
                value: _lunarMonth,
                decoration: const InputDecoration(labelText: 'Tháng âm'),
                items: List<int>.generate(12, (index) => index + 1)
                    .map(
                      (month) => DropdownMenuItem<int>(
                        value: month,
                        child: Text('Tháng $month'),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _lunarMonth = value;
                    _lunarDay = _lunarDay.clamp(1, _lunarMonthLength()).toInt();
                    if (_lunarLeap &&
                        (_lunarYear == null ||
                            !VietnamCalendarEngine.isLeapMonth(
                              _lunarYear!,
                              value,
                            ))) {
                      _lunarLeap = false;
                    }
                  });
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _lunarYearController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Năm âm',
            hintText: 'Ví dụ: 2026',
            prefixIcon: Icon(Icons.calendar_today_outlined),
          ),
          onChanged: (value) {
            final parsed = int.tryParse(value);
            setState(() {
              _lunarYear = parsed;
              if (_lunarLeap &&
                  (parsed == null ||
                      !VietnamCalendarEngine.isLeapMonth(
                        parsed,
                        _lunarMonth,
                      ))) {
                _lunarLeap = false;
              }
              _lunarDay = _lunarDay.clamp(1, _lunarMonthLength()).toInt();
            });
          },
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _lunarLeap,
          onChanged: (value) {
            final next = value ?? false;
            final y = _lunarYear;
            if (next &&
                (y == null ||
                    !VietnamCalendarEngine.isLeapMonth(y, _lunarMonth))) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Tháng này không phải tháng nhuận trong năm đã chọn.',
                  ),
                ),
              );
              return;
            }
            setState(() => _lunarLeap = next);
          },
          title: const Text('Tháng nhuận'),
          subtitle: Text('Tháng này có ${_lunarMonthLength()} ngày.'),
        ),
        const SizedBox(height: 8),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kết quả dương lịch', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              if (solar != null) ...[
                Text(
                  solar.display,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  VietnamCalendarEngine.weekdayLabel(solar.weekday),
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfoChip(label: 'Ngày ${CanChi.forSolarDate(solar).name}'),
                    _InfoChip(
                      label: 'Năm âm ${CanChi.forLunarYear(year!).name}',
                    ),
                  ],
                ),
              ] else
                Text(
                  error ?? 'Chưa có kết quả.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  int? _leapMonthOfLunarYear(int year) {
    try {
      final months = VietnamCalendarEngine.monthsInLunarYear(year);
      for (final month in months) {
        if (month.isLeap) return month.month;
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  int _lunarMonthLength() {
    final year = _lunarYear;
    if (year == null) return 30;
    try {
      return VietnamCalendarEngine.daysInLunarMonth(
        LunarDate(day: 1, month: _lunarMonth, year: year, isLeap: _lunarLeap),
      );
    } catch (_) {
      return 30;
    }
  }

  Future<void> _pickSolarDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _solar.toDateTime(),
      firstDate: DateTime(1800, 1, 1),
      lastDate: DateTime(2199, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày dương lịch',
    );
    if (picked == null) return;
    setState(() => _solar = SolarDate.fromDateTime(picked));
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
