import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/picker_field.dart';
import '../../../core/widgets/surface_card.dart';
import '../../calendar/domain/can_chi.dart';
import '../../calendar/domain/lich_phap_engine.dart';
import '../../calendar/domain/solar_date.dart';
import '../../calendar/domain/vietnam_calendar_engine.dart';
import '../../calendar/presentation/day_detail_screen.dart';
import '../domain/good_day_search.dart';

/// Công cụ "Tìm ngày tốt theo việc": quét từng ngày bằng kho lịch pháp.
class GoodDaysScreen extends ConsumerStatefulWidget {
  const GoodDaysScreen({super.key});

  @override
  ConsumerState<GoodDaysScreen> createState() => _GoodDaysScreenState();
}

class _GoodDaysScreenState extends ConsumerState<GoodDaysScreen> {
  static const List<int> _rangeOptions = <int>[30, 60, 90];

  LichPhapPurpose _purpose = lichPhapPurposes.first;
  int _days = 30;
  SolarDate _start = SolarDate.fromDateTime(DateTime.now());

  SolarDate get _today => SolarDate.fromDateTime(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final catalogAsync = ref.watch(lichPhapCatalogProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tìm ngày tốt theo việc',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: catalogAsync.when(
          loading: () => const LoadingView(label: 'Đang tải kho lịch pháp…'),
          error:
              (error, _) => ErrorView(
                message: 'Không tải được kho lịch pháp: $error',
                onRetry: () => ref.invalidate(lichPhapCatalogProvider),
              ),
          data: (catalog) {
            final results = findGoodDays(
              purpose: _purpose,
              start: _start,
              days: _days,
              catalog: catalog,
            );
            final end = _start.addDays(_days - 1);
            final noteStyle = theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            );
            final sourceNames = catalog.sources
                .map((source) => source.title)
                .join(', ');
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              children: [
                Text(
                  'Chọn mục đích và khoảng ngày; ứng dụng quét từng ngày bằng '
                  'kho lịch pháp nội bộ và xếp ngày có yếu tố thuận lên '
                  'trước. Tất cả hoạt động offline.',
                  style: noteStyle,
                ),
                const SizedBox(height: 14),
                SurfaceCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 20,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mục đích',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          for (final purpose in lichPhapPurposes)
                            ChoiceChip(
                              label: Text(purpose.label),
                              selected: purpose.id == _purpose.id,
                              onSelected: (_) {
                                setState(() => _purpose = purpose);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Khoảng ngày',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: <ButtonSegment<int>>[
                            for (final days in _rangeOptions)
                              ButtonSegment<int>(
                                value: days,
                                label: Text('$days ngày'),
                              ),
                          ],
                          selected: <int>{_days},
                          onSelectionChanged: (values) {
                            setState(() => _days = values.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: PickerField(
                              icon: Icons.event_rounded,
                              label: 'Bắt đầu từ ngày',
                              value:
                                  _start == _today
                                      ? 'Hôm nay • ${_start.display}'
                                      : '${_start.display} '
                                          '(${VietnamCalendarEngine.weekdayLabel(_start.weekday)})',
                              onTap: _pickStartDate,
                            ),
                          ),
                          if (_start != _today) ...[
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Về hôm nay',
                              onPressed: () => setState(() => _start = _today),
                              icon: const Icon(Icons.today_rounded),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (results.isEmpty)
                  EmptyState(
                    icon: Icons.event_busy_rounded,
                    title: 'Không có ngày phù hợp',
                    message:
                        'Không có ngày nào trong ${_start.display} – '
                        '${end.display} có yếu tố thuận/kỵ đã xác minh cho '
                        '“${_purpose.label}”. Thử mục đích hoặc khoảng ngày '
                        'khác.',
                  )
                else ...[
                  Text(
                    'Tìm thấy ${results.length} ngày có yếu tố liên quan đến '
                    '“${_purpose.label}” trong $_days ngày từ '
                    '${_start.display} đến ${end.display}; xếp ngày thuận lên '
                    'trước.',
                    style: noteStyle,
                  ),
                  const SizedBox(height: 12),
                  for (final result in results) ...[
                    _GoodDayCard(result: result),
                    const SizedBox(height: 12),
                  ],
                ],
                const SizedBox(height: 6),
                SurfaceCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, color: scheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Kết quả chỉ mang tính tham khảo theo lệ truyền '
                          'thống: chỉ các yếu tố đã có công thức tính trong '
                          'kho lịch pháp mới được nêu, không cộng điểm và '
                          'không tự quy ra một nhãn tốt/xấu duy nhất. Ngày '
                          'không có yếu tố thuận/kỵ đã xác minh cho việc '
                          'này không được liệt kê. Nguồn: $sourceNames — '
                          '${catalog.licenseStatus}',
                          style: noteStyle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _start.toDateTime(),
      firstDate: DateTime(1800, 1, 1),
      lastDate: DateTime(2199, 12, 31),
      locale: const Locale('vi'),
      helpText: 'Chọn ngày bắt đầu',
    );
    if (picked != null) {
      setState(() => _start = SolarDate.fromDateTime(picked));
    }
  }
}

class _GoodDayCard extends StatelessWidget {
  const _GoodDayCard({required this.result});

  final GoodDayResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final day = result.day;
    final solar = day.solar;
    final lunar = day.lunar;
    final verdict = result.evaluation.verdict;
    final favorable = verdict == 'thuan_loi';
    final negativeOnly = verdict == 'co_yeu_to_ky';
    final tagLabel =
        favorable
            ? 'Thuận lợi'
            : negativeOnly
            ? 'Có yếu tố kỵ'
            : 'Có yếu tố thuận';
    final tagBackground =
        favorable
            ? scheme.primaryContainer
            : negativeOnly
            ? scheme.errorContainer
            : scheme.secondaryContainer;
    final tagForeground =
        favorable
            ? scheme.onPrimaryContainer
            : negativeOnly
            ? scheme.onErrorContainer
            : scheme.onSecondaryContainer;
    final truc = day.truc;
    final canChi = CanChi.forSolarDate(solar);
    final lunarLabel =
        '${lunar.day} '
        '${VietnamCalendarEngine.lunarMonthDisplay(lunar.month, isLeap: lunar.isLeap)} '
        'năm ${lunar.year}';

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      semanticLabel: 'Ngày ${solar.display}, $tagLabel, xem chi tiết ngày',
      onTap: () {
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(builder: (_) => DayDetailScreen(date: solar)),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 66,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${solar.day}',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.w800,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${solar.month}/${solar.year}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '${VietnamCalendarEngine.weekdayLabel(solar.weekday)}, '
                            '${solar.display}',
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tagBackground,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            tagLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tagForeground,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Âm lịch: $lunarLabel',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Can Chi: ${canChi.name} • Trực: '
                      '${truc?.name ?? 'Không có dữ liệu'}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final factor in result.evaluation.factors)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${factor.kind == LichPhapFactorKind.positive ? '＋' : '－'} '
                '[${factor.layer}] ${factor.text}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color:
                      factor.kind == LichPhapFactorKind.positive
                          ? scheme.primary
                          : scheme.error,
                ),
              ),
            ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  'Xem chi tiết ngày',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
