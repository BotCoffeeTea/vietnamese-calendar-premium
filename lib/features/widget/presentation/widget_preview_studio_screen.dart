import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/domain/event_models.dart';
import '../domain/widget_data_provider.dart';
import '../domain/widget_models.dart';
import 'widget_preview.dart';

/// Trang quản lý Widget và Preview Studio tích hợp trong ứng dụng.
class WidgetPreviewStudioScreen extends ConsumerStatefulWidget {
  const WidgetPreviewStudioScreen({super.key});

  @override
  ConsumerState<WidgetPreviewStudioScreen> createState() =>
      _WidgetPreviewStudioScreenState();
}

class _WidgetPreviewStudioScreenState
    extends ConsumerState<WidgetPreviewStudioScreen> {
  Map<String, WidgetConfig> _profiles = <String, WidgetConfig>{};
  List<WidgetInstanceInfo> _instances = const <WidgetInstanceInfo>[];
  String _selectedProfileId = WidgetConfig.profileIdForSize(WidgetSize.small);
  bool _sample = false;
  bool _loading = true;
  bool _saving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final store = ref.read(widgetConfigStoreProvider);
      final profiles = await store.loadAll();
      final instances = await ref.read(widgetBridgeProvider).getInstances();
      final instanceConfigs =
          await ref.read(widgetBridgeProvider).getInstanceConfigs();
      for (final instance in instances) {
        final profileId = _profileIdForInstance(instance);
        final storedConfig = instanceConfigs[instance.id];
        profiles.putIfAbsent(
          profileId,
          () =>
              storedConfig?.copyWith(profileId: profileId) ??
              WidgetConfig.defaultsFor(
                instance.size,
              ).copyWith(profileId: profileId),
        );
      }
      if (!mounted) return;
      setState(() {
        _profiles = profiles;
        _instances = instances;
        _loading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$error';
      });
    }
  }

  WidgetConfig get _config =>
      _profiles[_selectedProfileId] ??
      WidgetConfig.defaultsFor(
        WidgetSize.small,
      ).copyWith(profileId: _selectedProfileId);

  void _updateConfig(WidgetConfig next) {
    setState(() {
      _profiles = <String, WidgetConfig>{..._profiles, next.profileId: next};
    });
  }

  void _selectSize(WidgetSize size) {
    final profileId = WidgetConfig.profileIdForSize(size);
    setState(() {
      _profiles = <String, WidgetConfig>{
        ..._profiles,
        profileId: _profiles[profileId] ?? WidgetConfig.defaultsFor(size),
      };
      _selectedProfileId = profileId;
    });
  }

  void _selectInstance(WidgetInstanceInfo instance) {
    final profileId = _profileIdForInstance(instance);
    setState(() {
      _profiles = <String, WidgetConfig>{
        ..._profiles,
        profileId:
            _profiles[profileId] ??
            WidgetConfig.defaultsFor(
              instance.size,
            ).copyWith(profileId: profileId),
      };
      _selectedProfileId = profileId;
    });
  }

  String _profileIdForInstance(WidgetInstanceInfo instance) {
    final profileId = instance.profileId?.trim();
    if (profileId != null && profileId.isNotEmpty) return profileId;
    return 'instance:${instance.id}';
  }

  String? _instanceIdForProfile(String profileId) {
    if (!profileId.startsWith('instance:')) return null;
    return profileId.substring('instance:'.length);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final config = _config;
      final instanceId = _instanceIdForProfile(config.profileId);
      final manager = ref.read(widgetUpdateManagerProvider);
      await manager.saveConfig(config, instanceId: instanceId);
      final events =
          ref.read(eventsProvider).valueOrNull ??
          await ref.read(eventRepositoryProvider).getAll();
      final catalog = ref.read(lichPhapCatalogProvider).valueOrNull;
      await manager.refresh(
        events: events,
        catalog: catalog,
        requestUpdate: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã lưu cấu hình widget.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được cấu hình: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final eventsAsync = ref.watch(eventsProvider);
    final catalogAsync = ref.watch(lichPhapCatalogProvider);
    final events = eventsAsync.valueOrNull ?? const <AppEvent>[];
    final catalog = catalogAsync.valueOrNull;
    final config = _config;
    final provider = WidgetDataProvider(catalog: catalog);
    final payload =
        _sample
            ? provider.buildSample()
            : provider.build(events: events, now: DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Widget màn hình chính',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child:
            _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
                  children: [
                    const SectionTitle(
                      title: 'Preview Studio',
                      subtitle:
                          'Xem trước bốn kích thước widget bằng dữ liệu hiện có',
                    ),
                    const SizedBox(height: 10),
                    if (_loadError != null) ...[
                      SurfaceCard(
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: scheme.error,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Không đọc được cấu hình native: $_loadError',
                                style: theme.textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Kích thước', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SegmentedButton<WidgetSize>(
                              showSelectedIcon: false,
                              segments: WidgetSize.values
                                  .map(
                                    (size) => ButtonSegment<WidgetSize>(
                                      value: size,
                                      label: Text(size.label),
                                    ),
                                  )
                                  .toList(growable: false),
                              selected: <WidgetSize>{config.size},
                              onSelectionChanged: (values) {
                                _selectSize(values.first);
                              },
                            ),
                          ),
                          if (_instances.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'Widget đang đặt trên màn hình chính',
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _instances
                                  .map(
                                    (instance) => ChoiceChip(
                                      label: Text(
                                        '${instance.size.label} • ${instance.id}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      selected:
                                          _selectedProfileId ==
                                          'instance:${instance.id}',
                                      onSelected:
                                          (_) => _selectInstance(instance),
                                    ),
                                  )
                                  .toList(growable: false),
                            ),
                          ],
                          const SizedBox(height: 10),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Dùng dữ liệu mẫu'),
                            subtitle: const Text(
                              'Chỉ dùng trong Preview Studio và được ghi rõ là dữ liệu mẫu',
                            ),
                            value: _sample,
                            onChanged:
                                (value) => setState(() => _sample = value),
                          ),
                          if (_sample)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Dữ liệu mẫu',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSecondaryContainer,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          const SizedBox(height: 10),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 380),
                              child: WidgetPreview(
                                config: config,
                                payload: payload,
                                now: DateTime.now(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Widget ${config.size.label} • ${config.colorTheme.label} • '
                            '${config.themeMode.label} • Cỡ chữ '
                            '${config.textSize.label}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const SectionTitle(
                      title: 'Tùy chỉnh widget',
                      subtitle:
                          'Mỗi kích thước và mỗi widget đang đặt có cấu hình riêng',
                    ),
                    const SizedBox(height: 10),
                    SurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Chủ đề màu', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SegmentedButton<WidgetColorTheme>(
                              showSelectedIcon: false,
                              segments: WidgetColorTheme.values
                                  .map(
                                    (themeOption) =>
                                        ButtonSegment<WidgetColorTheme>(
                                          value: themeOption,
                                          label: Text(themeOption.label),
                                        ),
                                  )
                                  .toList(growable: false),
                              selected: <WidgetColorTheme>{config.colorTheme},
                              onSelectionChanged: (values) {
                                _updateConfig(
                                  config.copyWith(colorTheme: values.first),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Nền sáng/tối',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SegmentedButton<WidgetThemeMode>(
                              showSelectedIcon: false,
                              segments: WidgetThemeMode.values
                                  .map(
                                    (mode) => ButtonSegment<WidgetThemeMode>(
                                      value: mode,
                                      label: Text(mode.label),
                                    ),
                                  )
                                  .toList(growable: false),
                              selected: <WidgetThemeMode>{config.themeMode},
                              onSelectionChanged: (values) {
                                _updateConfig(
                                  config.copyWith(themeMode: values.first),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text('Cỡ chữ', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SegmentedButton<WidgetTextSize>(
                              showSelectedIcon: false,
                              segments: WidgetTextSize.values
                                  .map(
                                    (textSize) => ButtonSegment<WidgetTextSize>(
                                      value: textSize,
                                      label: Text(textSize.label),
                                    ),
                                  )
                                  .toList(growable: false),
                              selected: <WidgetTextSize>{config.textSize},
                              onSelectionChanged: (values) {
                                _updateConfig(
                                  config.copyWith(textSize: values.first),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Định dạng giờ',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            segments: const <ButtonSegment<bool>>[
                              ButtonSegment<bool>(
                                value: true,
                                label: Text('24h'),
                              ),
                              ButtonSegment<bool>(
                                value: false,
                                label: Text('12h'),
                              ),
                            ],
                            selected: <bool>{config.use24Hour},
                            onSelectionChanged: (values) {
                              _updateConfig(
                                config.copyWith(use24Hour: values.first),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Số lượng sự kiện hiển thị: ${config.eventLimit}',
                            style: theme.textTheme.titleSmall,
                          ),
                          Slider(
                            value: config.eventLimit.toDouble(),
                            min: WidgetConfig.minEventLimit.toDouble(),
                            max: WidgetConfig.maxEventLimit.toDouble(),
                            divisions:
                                WidgetConfig.maxEventLimit -
                                WidgetConfig.minEventLimit,
                            label: '${config.eventLimit}',
                            onChanged: (value) {
                              _updateConfig(
                                config.copyWith(eventLimit: value.round()),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SurfaceCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          _toggle(
                            config,
                            'Giờ hệ thống',
                            config.showClock,
                            (value) => config.copyWith(showClock: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Ngày dương',
                            config.showSolarDate,
                            (value) => config.copyWith(showSolarDate: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Ngày âm',
                            config.showLunarDate,
                            (value) => config.copyWith(showLunarDate: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Thứ trong tuần',
                            config.showWeekday,
                            (value) => config.copyWith(showWeekday: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Lịch tháng',
                            config.showMonthCalendar,
                            (value) =>
                                config.copyWith(showMonthCalendar: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Sự kiện',
                            config.showEvents,
                            (value) => config.copyWith(showEvents: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Dấu chấm sự kiện',
                            config.showEventDots,
                            (value) => config.copyWith(showEventDots: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Can Chi',
                            config.showCanChi,
                            (value) => config.copyWith(showCanChi: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Tiết khí',
                            config.showSolarTerm,
                            (value) => config.copyWith(showSolarTerm: value),
                          ),
                          const Divider(height: 1),
                          _toggle(
                            config,
                            'Thông tin phong thủy',
                            config.showPhongThuy,
                            (value) => config.copyWith(showPhongThuy: value),
                          ),
                          const Divider(height: 1),
                          SwitchListTile.adaptive(
                            title: const Text('Ẩn tên sự kiện'),
                            subtitle: const Text(
                              'Bảo vệ quyền riêng tư khi hiển thị trên màn hình chính',
                            ),
                            value: config.hideEventTitles,
                            onChanged: (value) {
                              _updateConfig(
                                config.copyWith(hideEventTitles: value),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saving ? 'Đang lưu…' : 'Lưu cấu hình'),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Widget hoạt động offline bằng dữ liệu đã lưu từ ứng dụng; '
                      'không cần Internet. Giờ hiển thị theo giờ hệ thống thiết bị '
                      'và cập nhật theo giới hạn của hệ điều hành.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
      ),
    );
  }

  Widget _toggle(
    WidgetConfig config,
    String title,
    bool value,
    WidgetConfig Function(bool) update,
  ) {
    return SwitchListTile.adaptive(
      title: Text(title),
      value: value,
      onChanged: (enabled) => _updateConfig(update(enabled)),
    );
  }
}
