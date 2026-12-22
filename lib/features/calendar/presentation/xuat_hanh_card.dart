import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/almanac.dart';
import '../domain/solar_date.dart';
import '../domain/vietnam_calendar_engine.dart';
import '../domain/xuat_hanh.dart';

/// Thẻ tách riêng bốn hệ thống xuất hành: giờ hoàng đạo/hắc đạo, giờ xuất
/// hành sáu trạng thái, hướng Tài Thần và hướng Hỷ Thần.
class XuatHanhCard extends ConsumerStatefulWidget {
  const XuatHanhCard({super.key, required this.date});

  final SolarDate date;

  @override
  ConsumerState<XuatHanhCard> createState() => _XuatHanhCardState();
}

class _XuatHanhCardState extends ConsumerState<XuatHanhCard> {
  String? _purposeId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final almanac = VietnamCalendarEngine.almanacFor(widget.date);
    final catalogAsync = ref.watch(xuatHanhCatalogProvider);
    final noteStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );

    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
            title: 'Xuất hành',
            subtitle:
                'Tách bốn hệ thống; dữ liệu tham khảo, chưa đối chiếu bản in',
          ),
          const SizedBox(height: 12),
          Text(
            'Can ngày: ${almanac.dayCanChi.name}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          catalogAsync.when(
            loading:
                () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
            error:
                (error, _) => Text(
                  'Không tải được dữ liệu xuất hành: $error',
                  style: noteStyle,
                ),
            data: (catalog) => _buildBody(context, almanac, catalog, noteStyle),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AlmanacInfo almanac,
    XuatHanhCatalog catalog,
    TextStyle? noteStyle,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canIndex = almanac.dayCanChi.canIndex;
    final hoangDao = catalog.systemById('gio_hoang_dao');
    final gioXuatHanh = catalog.systemById('gio_xuat_hanh');
    final taiSystem = catalog.systemById('huong_tai_than');
    final hySystem = catalog.systemById('huong_hy_than');
    final tai = catalog.taiThanForCan(canIndex);
    final hy = catalog.hyThanForCan(canIndex);
    final selectedPurpose =
        _purposeId == null ? null : catalog.purposeById(_purposeId!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Hệ quy chiếu: ${catalog.referenceFrame}', style: noteStyle),
        const SizedBox(height: 16),
        _SystemHeader(
          title: '1. Giờ hoàng đạo / hắc đạo',
          system: hoangDao,
          sourceLine:
              hoangDao == null ? '' : catalog.sourceLine(hoangDao.sourceIds),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final hour in almanac.hours)
              _SoftTag(
                label: '${hour.branchName} ${hour.timeRange}',
                color:
                    hour.isAuspicious
                        ? scheme.primaryContainer
                        : scheme.surfaceContainerHighest,
                foreground:
                    hour.isAuspicious
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Màu nhấn: giờ hoàng đạo (${almanac.auspiciousHours.length} giờ); '
          'màu trung tính: giờ hắc đạo. Bảng 12 giờ đã có, tách riêng khỏi '
          'bảng giờ xuất hành sáu trạng thái.',
          style: noteStyle,
        ),
        const Divider(height: 28),
        _SystemHeader(
          title: '2. Giờ xuất hành sáu trạng thái',
          system: gioXuatHanh,
          sourceLine:
              gioXuatHanh == null
                  ? ''
                  : catalog.sourceLine(gioXuatHanh.sourceIds),
        ),
        const SizedBox(height: 6),
        Text(
          'Thuật toán Lý Thuần Phong chưa được xác minh nên chưa gán trạng '
          'thái cho giờ cụ thể; bảng dưới là ý nghĩa tham khảo của sáu trạng '
          'thái.',
          style: noteStyle,
        ),
        const SizedBox(height: 6),
        for (final state in catalog.states)
          _StateTile(catalog: catalog, state: state),
        const Divider(height: 28),
        _SystemHeader(
          title: '3. Hướng Tài Thần theo thiên can ngày',
          system: taiSystem,
          sourceLine:
              taiSystem == null ? '' : catalog.sourceLine(taiSystem.sourceIds),
        ),
        const SizedBox(height: 8),
        _DirectionDetail(
          catalog: catalog,
          direction: tai,
          canName: almanac.dayCanChi.name,
          emptyText: 'Không có dữ liệu hướng Tài Thần cho can ngày này.',
        ),
        const Divider(height: 28),
        _SystemHeader(
          title: '4. Hướng Hỷ Thần theo thiên can ngày',
          system: hySystem,
          sourceLine:
              hySystem == null ? '' : catalog.sourceLine(hySystem.sourceIds),
        ),
        const SizedBox(height: 8),
        _DirectionDetail(
          catalog: catalog,
          direction: hy,
          canName: almanac.dayCanChi.name,
          emptyText: 'Không có dữ liệu hướng Hỷ Thần cho can ngày này.',
        ),
        const SizedBox(height: 12),
        Text(
          'Hướng Tài Thần/Hỷ Thần là hệ riêng theo thiên can ngày; không dùng '
          'thay cho giờ hoàng đạo hay giờ xuất hành và không thay thế khuyến '
          'nghị an toàn giao thông, thời tiết, sức khỏe hay lịch trình thực tế.',
          style: noteStyle,
        ),
        const Divider(height: 28),
        _buildPurposeLookup(
          context,
          almanac,
          catalog,
          selectedPurpose,
          noteStyle,
        ),
        const SizedBox(height: 12),
        Text('Ghi chú dữ liệu: ${catalog.licenseStatus}', style: noteStyle),
        const SizedBox(height: 4),
        Text(catalog.variantNotes, style: noteStyle),
      ],
    );
  }

  Widget _buildPurposeLookup(
    BuildContext context,
    AlmanacInfo almanac,
    XuatHanhCatalog catalog,
    XuatHanhPurpose? selected,
    TextStyle? noteStyle,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canIndex = almanac.dayCanChi.canIndex;
    final canName = almanac.dayCanChi.name;
    final gioHoangDao = catalog.systemById('gio_hoang_dao');
    final gioXuatHanh = catalog.systemById('gio_xuat_hanh');
    final taiSystem = catalog.systemById('huong_tai_than');
    final hySystem = catalog.systemById('huong_hy_than');
    final tai = catalog.taiThanForCan(canIndex);
    final hy = catalog.hyThanForCan(canIndex);
    final hours = almanac.auspiciousHours;
    final hoursText =
        hours.isEmpty
            ? 'Không có giờ hoàng đạo trong bảng'
            : hours
                .map((hour) => '${hour.branchName} ${hour.timeRange}')
                .join(' • ');
    final directionSources = <String>[
      if (taiSystem != null) ...taiSystem.sourceIds,
      if (hySystem != null) ...hySystem.sourceIds,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Tra cứu xuất hành theo mục đích',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Chọn mục đích để xem giờ hoàng đạo, hướng Tài/Hỷ Thần và ghi chú '
          'tham khảo. Không có kết luận tốt/xấu chung cho cả ngày.',
          style: noteStyle,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final purpose in catalog.purposes)
              ChoiceChip(
                label: Text(purpose.label),
                selected: _purposeId == purpose.id,
                onSelected:
                    (selectedNow) => setState(
                      () => _purposeId = selectedNow ? purpose.id : null,
                    ),
              ),
          ],
        ),
        if (selected != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mục đích: ${selected.label}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(selected.note, style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                if (selected.focusDirections.contains('tai_than') &&
                    tai != null)
                  _PurposeLine(
                    label: 'Hướng Tài Thần',
                    value: '$canName → ${tai.direction}',
                    note:
                        '${tai.notionLabel}. '
                        '${catalog.sourceLine(tai.sourceIds)}',
                    noteStyle: noteStyle,
                  ),
                if (selected.focusDirections.contains('hy_than') && hy != null)
                  _PurposeLine(
                    label: 'Hướng Hỷ Thần',
                    value: '$canName → ${hy.direction}',
                    note:
                        '${hy.notionLabel}. '
                        '${catalog.sourceLine(hy.sourceIds)}',
                    noteStyle: noteStyle,
                  ),
                if (selected.focusDirections.isEmpty)
                  _PurposeLine(
                    label: 'Hướng Tài Thần / Hỷ Thần',
                    value: 'Không gắn riêng hướng cho mục đích này',
                    note:
                        'Nguồn bảng hướng: '
                        '${catalog.sourceTitles(directionSources)}',
                    noteStyle: noteStyle,
                  ),
                _PurposeLine(
                  label: 'Giờ hoàng đạo hôm nay',
                  value: hoursText,
                  note:
                      'Bảng 12 giờ hoàng đạo/hắc đạo. '
                      '${catalog.sourceLine(gioHoangDao?.sourceIds ?? const <String>[])}',
                  noteStyle: noteStyle,
                ),
                _PurposeLine(
                  label: 'Giờ xuất hành sáu trạng thái',
                  value: gioXuatHanh?.statusLabel ?? 'Chưa xác minh thuật toán',
                  note:
                      'Chưa gán trạng thái cho giờ cụ thể; chỉ tham khảo ý '
                      'nghĩa sáu trạng thái. '
                      '${catalog.sourceLine(gioXuatHanh?.sourceIds ?? const <String>[])}',
                  noteStyle: noteStyle,
                ),
                const SizedBox(height: 4),
                Text(
                  'Nguồn theo từng bảng: giờ hoàng đạo — '
                  '${catalog.sourceTitles(gioHoangDao?.sourceIds ?? const <String>[])}; '
                  'giờ xuất hành — '
                  '${catalog.sourceTitles(gioXuatHanh?.sourceIds ?? const <String>[])}; '
                  'hướng Tài Thần — '
                  '${catalog.sourceTitles(taiSystem?.sourceIds ?? const <String>[])}; '
                  'hướng Hỷ Thần — '
                  '${catalog.sourceTitles(hySystem?.sourceIds ?? const <String>[])}.',
                  style: noteStyle,
                ),
                const SizedBox(height: 4),
                Text(
                  'Chỉ là thông tin tham khảo theo truyền thống; không thay thế '
                  'cảnh báo an toàn giao thông, thời tiết, sức khỏe hay lịch '
                  'trình thực tế.',
                  style: noteStyle,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _SystemHeader extends StatelessWidget {
  const _SystemHeader({
    required this.title,
    required this.system,
    required this.sourceLine,
  });

  final String title;
  final XuatHanhSystem? system;
  final String sourceLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final noteStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final current = system;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        if (current != null) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _SoftTag(
                label: current.systemName,
                color: scheme.secondaryContainer,
                foreground: scheme.onSecondaryContainer,
              ),
              _SoftTag(
                label: current.statusLabel,
                color:
                    current.isUnverified
                        ? scheme.errorContainer
                        : scheme.primaryContainer,
                foreground:
                    current.isUnverified
                        ? scheme.onErrorContainer
                        : scheme.onPrimaryContainer,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(current.meaning, style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text('Cách tính: ${current.calculationMethod}', style: noteStyle),
          const SizedBox(height: 2),
          Text('Chu kỳ: ${current.cycle}', style: noteStyle),
          if (current.note.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(current.note, style: noteStyle),
          ],
          if (sourceLine.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(sourceLine, style: noteStyle),
          ],
        ],
      ],
    );
  }
}

class _StateTile extends StatelessWidget {
  const _StateTile({required this.catalog, required this.state});

  final XuatHanhCatalog catalog;
  final XuatHanhState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final noteStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.fromLTRB(0, 0, 0, 10),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: Text(
        state.label,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        '${state.notionLabel} • Phù hợp: ${state.goodFor.join(', ')}',
        style: noteStyle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      children: [
        Text('Ý nghĩa: ${state.meaning}', style: theme.textTheme.bodySmall),
        const SizedBox(height: 4),
        Text(
          'Quan niệm: ${state.notionLabel}',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text('Cách tính: ${state.calculationMethod}', style: noteStyle),
        const SizedBox(height: 4),
        Text('Chu kỳ: ${state.cycle}', style: noteStyle),
        const SizedBox(height: 4),
        Text(
          'Việc phù hợp: ${state.goodFor.join(', ')}',
          style: theme.textTheme.bodySmall,
        ),
        if (state.avoid.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Nên thận trọng: ${state.avoid.join(', ')}',
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (state.variantNotes.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('Dị bản: ${state.variantNotes}', style: noteStyle),
        ],
        const SizedBox(height: 4),
        Text(
          'Nguồn: ${catalog.sourceTitles(state.sourceIds)}',
          style: noteStyle,
        ),
        const SizedBox(height: 2),
        Text(
          'Trạng thái dữ liệu: ${_confidenceLabel(state.confidence)}',
          style: noteStyle,
        ),
      ],
    );
  }
}

class _DirectionDetail extends StatelessWidget {
  const _DirectionDetail({
    required this.catalog,
    required this.direction,
    required this.canName,
    required this.emptyText,
  });

  final XuatHanhCatalog catalog;
  final XuatHanhDirection? direction;
  final String canName;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final noteStyle = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final current = direction;
    if (current == null) {
      return Text(emptyText, style: noteStyle);
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Can ngày $canName → Hướng ${current.direction}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Quan niệm: ${current.notionLabel}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text('Ý nghĩa: ${current.meaning}', style: theme.textTheme.bodySmall),
          const SizedBox(height: 4),
          Text('Cách tính: ${current.calculationMethod}', style: noteStyle),
          const SizedBox(height: 2),
          Text('Chu kỳ: ${current.cycle}', style: noteStyle),
          const SizedBox(height: 4),
          Text(
            'Việc phù hợp: ${current.goodFor.join(', ')}',
            style: theme.textTheme.bodySmall,
          ),
          if (current.variantNotes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Dị bản: ${current.variantNotes}', style: noteStyle),
          ],
          const SizedBox(height: 4),
          Text(
            'Nguồn: ${catalog.sourceTitles(current.sourceIds)}',
            style: noteStyle,
          ),
          const SizedBox(height: 2),
          Text(
            'Trạng thái dữ liệu: ${_confidenceLabel(current.confidence)}',
            style: noteStyle,
          ),
        ],
      ),
    );
  }
}

class _PurposeLine extends StatelessWidget {
  const _PurposeLine({
    required this.label,
    required this.value,
    required this.note,
    required this.noteStyle,
  });

  final String label;
  final String value;
  final String note;
  final TextStyle? noteStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelLarge),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(note, style: noteStyle),
        ],
      ),
    );
  }
}

class _SoftTag extends StatelessWidget {
  const _SoftTag({
    required this.label,
    required this.color,
    required this.foreground,
  });

  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

String _confidenceLabel(String confidence) {
  if (confidence == 'needs_verification') {
    return 'Chưa xác minh / chưa đối chiếu bản in';
  }
  return confidence.isEmpty ? 'Chưa ghi' : confidence;
}
