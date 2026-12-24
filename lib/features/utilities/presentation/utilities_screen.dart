import 'package:flutter/material.dart';

import '../../../core/widgets/surface_card.dart';
import '../../calendar/presentation/lunar_year_screen.dart';
import '../../events/presentation/events_year_screen.dart';
import '../../notes/presentation/notes_screen.dart';
import 'date_converter_screen.dart';
import 'good_days_screen.dart';
import 'lookup_screens.dart';

class UtilitiesScreen extends StatelessWidget {
  const UtilitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tools = <_ToolItem>[
      _ToolItem(
        icon: Icons.sync_alt_rounded,
        title: 'Đổi âm dương',
        subtitle: 'Dương ↔ âm lịch',
        builder: (_) => const DateConverterScreen(),
      ),
      _ToolItem(
        icon: Icons.bedtime_outlined,
        title: 'Lịch âm năm',
        subtitle: '12 tháng âm, ngày đặc biệt',
        builder: (_) => const LunarYearScreen(),
      ),
      _ToolItem(
        icon: Icons.event_note_outlined,
        title: 'Sự kiện trong năm',
        subtitle: 'Sự kiện theo 12 tháng dương',
        builder: (_) => const EventsYearScreen(),
      ),
      _ToolItem(
        icon: Icons.auto_awesome_outlined,
        title: 'Tra cứu Can Chi',
        subtitle: 'Ngày, tháng, năm',
        builder: (_) => const CanChiLookupScreen(),
      ),
      _ToolItem(
        icon: Icons.eco_outlined,
        title: 'Tiết khí',
        subtitle: '24 tiết theo năm',
        builder: (_) => const SolarTermsScreen(),
      ),
      _ToolItem(
        icon: Icons.calendar_today_outlined,
        title: 'Ngày tốt/xấu',
        subtitle: 'Trực, giờ, hướng',
        builder: (_) => const AlmanacLookupScreen(),
      ),
      _ToolItem(
        icon: Icons.event_available_rounded,
        title: 'Tìm ngày tốt theo việc',
        subtitle: 'Cưới hỏi, khai trương…',
        builder: (_) => const GoodDaysScreen(),
      ),
      _ToolItem(
        icon: Icons.cake_outlined,
        title: 'Tuổi & ngày sinh',
        subtitle: 'Âm lịch, con giáp',
        builder: (_) => const BirthLookupScreen(),
      ),
      _ToolItem(
        icon: Icons.sticky_note_2_outlined,
        title: 'Sổ tay',
        subtitle: 'Ghi chú cá nhân',
        builder: (_) => const NotesScreen(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Tiện ích',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
          children: [
            Text(
              'Công cụ tra cứu lịch, Can Chi, tiết khí và ghi chú. Tất cả hoạt động offline.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Column(
              children: [
                for (final tool in tools) ...[
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    semanticLabel: '${tool.title}, ${tool.subtitle}',
                    onTap: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(builder: tool.builder),
                      );
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            tool.icon,
                            color: theme.colorScheme.onPrimaryContainer,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tool.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tool.subtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
            const SizedBox(height: 18),
            SurfaceCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Các thông tin ngày tốt/xấu, giờ hoàng đạo và hướng xuất hành '
                      'chỉ mang tính tham khảo theo lệ truyền thống. Không thay thế '
                      'tư vấn chuyên môn.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolItem {
  const _ToolItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.builder,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final WidgetBuilder builder;
}
