import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/providers.dart';
import '../../calendar/domain/lunar_date.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/event_models.dart';
import '../domain/reminder_timezone.dart';
import 'reminder_timezone_controller.dart';

class EventEditorScreen extends ConsumerStatefulWidget {
  const EventEditorScreen({
    super.key,
    this.event,
    this.initialDate,
    this.initialLunarDate,
  });

  final AppEvent? event;
  final SolarDate? initialDate;
  final LunarDate? initialLunarDate;

  @override
  ConsumerState<EventEditorScreen> createState() => _EventEditorScreenState();
}

class _EventEditorScreenState extends ConsumerState<EventEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _lunarYearController = TextEditingController();

  EventKind _kind = EventKind.other;
  CalendarType _calendarType = CalendarType.solar;
  EventCategory _category = EventCategory.other;
  SolarDate _solarDate = _today();
  int _lunarDay = 1;
  int _lunarMonth = 1;
  int? _lunarYear;
  bool _lunarLeap = false;
  bool _repeatYearly = false;
  LeapPolicy _leapPolicy = LeapPolicy.regular;
  int _reminderMinutesBefore = 0;
  int _timeMinutes = 480;
  bool _saving = false;

  static SolarDate _today() => SolarDate.fromDateTime(DateTime.now());

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    final fallbackSolar = widget.initialDate ?? _today();
    if (event != null) {
      _titleController.text = event.title;
      _descriptionController.text = event.description;
      _kind = event.kind;
      _calendarType = event.calendarType;
      _category = event.category;
      _solarDate = event.solarDate ?? fallbackSolar;
      _repeatYearly = event.repeatYearly;
      _leapPolicy = event.leapPolicy;
      _reminderMinutesBefore = event.reminderMinutesBefore;
      _timeMinutes = event.timeMinutes;
      if (event.calendarType == CalendarType.lunar) {
        _lunarDay = event.lunarDay ?? 1;
        _lunarMonth = event.lunarMonth ?? 1;
        _lunarYear = event.lunarYear ?? fallbackSolar.year;
        _lunarLeap = event.lunarLeap;
        _lunarYearController.text = '${_lunarYear ?? fallbackSolar.year}';
        try {
          final solar = VietnamCalendarEngine.lunarToSolar(
            LunarDate(
              day: _lunarDay,
              month: _lunarMonth,
              year: _lunarYear!,
              isLeap: _lunarLeap,
            ),
          );
          _solarDate = solar;
        } catch (_) {
          _solarDate = fallbackSolar;
        }
      }
    } else if (widget.initialLunarDate != null) {
      final lunar = widget.initialLunarDate!;
      _calendarType = CalendarType.lunar;
      _lunarDay = lunar.day;
      _lunarMonth = lunar.month;
      _lunarYear = lunar.year;
      _lunarLeap = lunar.isLeap;
      _lunarYearController.text = '${lunar.year}';
      try {
        _solarDate = VietnamCalendarEngine.lunarToSolar(lunar);
      } catch (_) {
        _solarDate = fallbackSolar;
      }
    } else {
      _solarDate = fallbackSolar;
      final lunar = VietnamCalendarEngine.solarToLunar(fallbackSolar);
      _lunarDay = lunar.day;
      _lunarMonth = lunar.month;
      _lunarYear = lunar.year;
      _lunarLeap = lunar.isLeap;
      _lunarYearController.text = '${lunar.year}';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _lunarYearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editing = widget.event != null;
    final timezoneMode =
        ref.watch(reminderTimezoneProvider).valueOrNull ??
        ReminderTimezoneMode.vietnam;
    final timezoneLabel = timezoneMode.fullLabel();

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Sửa sự kiện' : 'Thêm sự kiện'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Xóa sự kiện',
              onPressed: _saving ? null : _confirmDelete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            children: [
              TextFormField(
                controller: _titleController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Tiêu đề',
                  hintText: 'Ví dụ: Giỗ bà nội, Sinh nhật Minh…',
                  prefixIcon: Icon(Icons.event_note_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Vui lòng nhập tiêu đề.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              SegmentedButton<CalendarType>(
                segments: const <ButtonSegment<CalendarType>>[
                  ButtonSegment<CalendarType>(
                    value: CalendarType.solar,
                    label: Text('Dương lịch'),
                    icon: Icon(Icons.wb_sunny_outlined),
                  ),
                  ButtonSegment<CalendarType>(
                    value: CalendarType.lunar,
                    label: Text('Âm lịch'),
                    icon: Icon(Icons.nightlight_outlined),
                  ),
                ],
                selected: <CalendarType>{_calendarType},
                onSelectionChanged: (values) {
                  final next = values.first;
                  setState(() {
                    _calendarType = next;
                    if (next == CalendarType.solar) {
                      try {
                        _solarDate = VietnamCalendarEngine.lunarToSolar(
                          LunarDate(
                            day: _lunarDay,
                            month: _lunarMonth,
                            year: _lunarYear ?? _solarDate.year,
                            isLeap: _lunarLeap,
                          ),
                        );
                      } catch (_) {
                        // Giữ ngày dương hiện tại.
                      }
                    } else {
                      final lunar = VietnamCalendarEngine.solarToLunar(
                        _solarDate,
                      );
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
              if (_calendarType == CalendarType.solar)
                _buildSolarDateField(theme)
              else
                _buildLunarDateFields(theme),
              const SizedBox(height: 18),
              DropdownButtonFormField<EventKind>(
                value: _kind,
                decoration: const InputDecoration(
                  labelText: 'Loại sự kiện',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: EventKind.values
                    .map(
                      (kind) => DropdownMenuItem<EventKind>(
                        value: kind,
                        child: Text(kind.label),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _kind = value;
                    if (value == EventKind.birthday) {
                      _category = EventCategory.birthday;
                    } else if (value == EventKind.deathAnniversary) {
                      _category = EventCategory.memorial;
                    } else if (_category == EventCategory.birthday ||
                        _category == EventCategory.memorial) {
                      _category = EventCategory.family;
                    }
                  });
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<EventCategory>(
                value: _category,
                decoration: const InputDecoration(
                  labelText: 'Phân loại',
                  prefixIcon: Icon(Icons.label_outline_rounded),
                ),
                items: EventCategory.values
                    .map(
                      (category) => DropdownMenuItem<EventCategory>(
                        value: category,
                        child: Text(category.label),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Lặp lại hằng năm'),
                subtitle: Text(
                  _calendarType == CalendarType.lunar
                      ? 'Tự động tính lại ngày âm lịch mỗi năm, kể cả năm nhuận.'
                      : 'Tự động lặp lại theo ngày dương lịch mỗi năm.',
                ),
                value: _repeatYearly,
                onChanged: (value) => setState(() => _repeatYearly = value),
              ),
              if (_calendarType == CalendarType.lunar && _repeatYearly) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<LeapPolicy>(
                  value: _leapPolicy,
                  decoration: const InputDecoration(
                    labelText: 'Cách xử lý năm có tháng nhuận',
                    prefixIcon: Icon(Icons.sync_alt_rounded),
                  ),
                  items: LeapPolicy.values
                      .map(
                        (policy) => DropdownMenuItem<LeapPolicy>(
                          value: policy,
                          child: Text(policy.label),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    if (value != null) setState(() => _leapPolicy = value);
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  'Mặc định sự kiện âm lịch lặp lại theo tháng thường. Chọn '
                  '“Chỉ tháng nhuận” nếu chỉ muốn xuất hiện trong năm có '
                  'tháng nhuận; chọn “Cả hai” để có cả hai lần trong năm nhuận.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Nhắc trước'),
                subtitle: Text(
                  '${_reminderLabel(_reminderMinutesBefore)} • '
                  '${_formatTime(_timeMinutes)} $timezoneLabel',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _pickReminderOffset,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule_rounded),
                title: const Text('Giờ của sự kiện'),
                subtitle: Text('${_formatTime(_timeMinutes)} • $timezoneLabel'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: _pickTime,
              ),
              const SizedBox(height: 4),
              Text(
                'Múi giờ nhắc: $timezoneLabel. ${timezoneMode.description} '
                'Ngày âm lịch đã tính và dữ liệu đồng bộ giữ nguyên; đổi lựa '
                'chọn trong Cài đặt → Thông báo & nhắc lịch.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                minLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú',
                  hintText: 'Thông tin thêm về sự kiện…',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon:
              _saving
                  ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Icon(Icons.check_rounded),
          label: Text(editing ? 'Lưu thay đổi' : 'Lưu sự kiện'),
        ),
      ),
    );
  }

  Widget _buildSolarDateField(ThemeData theme) {
    return SurfaceField(
      icon: Icons.calendar_month_rounded,
      label: 'Ngày dương lịch',
      value: _solarDate.display,
      helper: VietnamCalendarEngine.weekdayLabel(_solarDate.weekday),
      onTap: _pickSolarDate,
    );
  }

  Widget _buildLunarDateFields(ThemeData theme) {
    final maxDay = _lunarMonthLength();
    final effectiveDay = _lunarDay.clamp(1, maxDay).toInt();
    String preview;
    try {
      final year = _lunarYear;
      if (year == null) {
        preview = 'Nhập năm âm lịch hợp lệ để xem ngày dương tương ứng.';
      } else {
        final solar = VietnamCalendarEngine.lunarToSolar(
          LunarDate(
            day: effectiveDay,
            month: _lunarMonth,
            year: year,
            isLeap: _lunarLeap,
          ),
        );
        preview =
            'Dương lịch tương ứng: ${solar.display} '
            '(${VietnamCalendarEngine.weekdayLabel(solar.weekday)})';
      }
    } catch (error) {
      preview =
          error is ArgumentError
              ? error.message ?? 'Ngày âm lịch chưa hợp lệ.'
              : 'Ngày âm lịch chưa hợp lệ.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                value: effectiveDay,
                decoration: const InputDecoration(labelText: 'Ngày'),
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
                decoration: const InputDecoration(labelText: 'Tháng'),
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
                    if (_lunarLeap) {
                      final year = _lunarYear;
                      if (year == null ||
                          !VietnamCalendarEngine.isLeapMonth(year, value)) {
                        _lunarLeap = false;
                      }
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
            labelText: 'Năm âm lịch',
            hintText: 'Ví dụ: 2026',
          ),
          validator: (value) {
            final year = int.tryParse(value ?? '');
            if (year == null || year < 1800 || year > 2199) {
              return 'Năm từ 1800 đến 2199.';
            }
            return null;
          },
          onChanged: (value) {
            final year = int.tryParse(value);
            setState(() {
              _lunarYear = year;
              if (_lunarLeap) {
                if (year == null ||
                    !VietnamCalendarEngine.isLeapMonth(year, _lunarMonth)) {
                  _lunarLeap = false;
                }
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
            final year = _lunarYear;
            if (next &&
                (year == null ||
                    !VietnamCalendarEngine.isLeapMonth(year, _lunarMonth))) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Tháng này không phải tháng nhuận trong năm đã chọn.',
                  ),
                ),
              );
              return;
            }
            setState(() {
              _lunarLeap = next;
              if (next) _leapPolicy = LeapPolicy.leapOnly;
            });
          },
          title: const Text('Tháng nhuận'),
          subtitle: Text(
            _lunarMonthLength() == 29
                ? 'Tháng này có 29 ngày.'
                : 'Tháng này có 30 ngày.',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          preview,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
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
      initialDate: _solarDate.toDateTime(),
      firstDate: DateTime(1800, 1, 1),
      lastDate: DateTime(2199, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày dương lịch',
    );
    if (picked == null) return;
    final solar = SolarDate.fromDateTime(picked);
    setState(() {
      _solarDate = solar;
      if (_calendarType == CalendarType.lunar) {
        final lunar = VietnamCalendarEngine.solarToLunar(solar);
        _lunarDay = lunar.day;
        _lunarMonth = lunar.month;
        _lunarYear = lunar.year;
        _lunarLeap = lunar.isLeap;
        _lunarYearController.text = '${lunar.year}';
      }
    });
  }

  Future<void> _pickReminderOffset() async {
    const options = <int, String>{
      0: 'Đúng giờ sự kiện',
      15: 'Trước 15 phút',
      60: 'Trước 1 giờ',
      180: 'Trước 3 giờ',
      1440: 'Trước 1 ngày',
      2880: 'Trước 2 ngày',
      4320: 'Trước 3 ngày',
      7200: 'Trước 5 ngày',
      10080: 'Trước 1 tuần',
    };
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (context) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            children: [
              const ListTile(
                title: Text(
                  'Chọn thời điểm nhắc',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Với ngày giỗ, sinh nhật có thể chọn trước 3–5 ngày để '
                  'chuẩn bị; giờ nhắc theo múi giờ đã chọn trong Cài đặt.',
                ),
              ),
              for (final entry in options.entries)
                RadioListTile<int>(
                  value: entry.key,
                  groupValue: _reminderMinutesBefore,
                  title: Text(entry.value),
                  onChanged: (value) {
                    if (value != null) Navigator.pop(context, value);
                  },
                ),
            ],
          ),
        );
      },
    );
    if (selected != null) {
      setState(() => _reminderMinutesBefore = selected);
    }
  }

  Future<void> _pickTime() async {
    final mode =
        ref.read(reminderTimezoneProvider).valueOrNull ??
        ReminderTimezoneMode.vietnam;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _timeMinutes ~/ 60,
        minute: _timeMinutes % 60,
      ),
      helpText: 'Chọn giờ nhắc theo ${mode.label}',
    );
    if (picked == null) return;
    setState(() => _timeMinutes = picked.hour * 60 + picked.minute);
  }

  String _reminderLabel(int minutes) {
    if (minutes == 0) return 'Đúng giờ sự kiện';
    if (minutes < 60) return 'Trước $minutes phút';
    if (minutes < 1440) return 'Trước ${minutes ~/ 60} giờ';
    return 'Trước ${minutes ~/ 1440} ngày';
  }

  String _formatTime(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    return '${hour.toString().padLeft(2, '0')}:'
        '${minute.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_calendarType == CalendarType.lunar && _lunarYear == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập năm âm lịch hợp lệ.')),
      );
      return;
    }
    if (_calendarType == CalendarType.lunar) {
      try {
        final solar = VietnamCalendarEngine.lunarToSolar(
          LunarDate(
            day: _lunarDay,
            month: _lunarMonth,
            year: _lunarYear!,
            isLeap: _lunarLeap,
          ),
        );
        _solarDate = solar;
      } catch (error) {
        final message =
            error is ArgumentError
                ? (error.message ?? 'Ngày âm lịch không hợp lệ.')
                : 'Ngày âm lịch không hợp lệ.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final existing = widget.event;
      final event = AppEvent(
        id: existing?.id ?? const Uuid().v4(),
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        kind: _kind,
        calendarType: _calendarType,
        solarDate:
            _calendarType == CalendarType.solar ? _solarDate : _solarDate,
        lunarDay: _lunarDay,
        lunarMonth: _lunarMonth,
        lunarYear: _lunarYear,
        lunarLeap: _lunarLeap,
        repeatYearly: _repeatYearly,
        leapPolicy: _leapPolicy,
        category: _category,
        reminderMinutesBefore: _reminderMinutesBefore,
        timeMinutes: _timeMinutes,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        deletedAt: null,
        source: _kind.isPersonal ? EventSource.personal : EventSource.calendar,
      );

      await ref.read(eventRepositoryProvider).save(event);
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
      final settings =
          ref.read(settingsProvider).valueOrNull ?? AppSettings.defaults;
      await ref
          .read(reminderSchedulerProvider)
          .syncAll(enabled: settings.notificationsEnabled);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không lưu được sự kiện: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final event = widget.event;
    if (event == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Xóa sự kiện?'),
          content: Text(
            'Sự kiện “${event.title}” sẽ được chuyển vào trạng thái đã xóa. '
            'Dữ liệu vẫn có thể khôi phục từ bản sao lưu.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Xóa'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    setState(() => _saving = true);
    try {
      await ref.read(eventRepositoryProvider).softDelete(event);
      ref.invalidate(eventsProvider);
      ref.invalidate(upcomingEventsProvider);
      ref.invalidate(occurrencesOnDateProvider);
      final settings =
          ref.read(settingsProvider).valueOrNull ?? AppSettings.defaults;
      await ref
          .read(reminderSchedulerProvider)
          .syncAll(enabled: settings.notificationsEnabled);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Không xóa được sự kiện: $error')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class SurfaceField extends StatelessWidget {
  const SurfaceField({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.helper,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? helper;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: '$label: $value',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              helperText: helper,
              prefixIcon: Icon(icon),
            ),
            child: Text(value, style: theme.textTheme.bodyLarge),
          ),
        ),
      ),
    );
  }
}
