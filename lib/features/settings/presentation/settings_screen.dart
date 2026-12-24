import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../events/data/notification_service.dart';
import '../../events/domain/reminder_timezone.dart';
import '../../events/presentation/reminder_timezone_controller.dart';
import '../../weather/data/location_service.dart';
import '../../weather/domain/weather_models.dart';
import '../../weather/presentation/location_search_screen.dart';
import '../domain/app_settings.dart';
import 'backup_screen.dart';
import 'settings_controller.dart';
import '../../firebase_sync/presentation/firebase_sync_screen.dart';
import '../../sync/presentation/sync_screen.dart';
import '../../widget/presentation/widget_preview_studio_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsAsync = ref.watch(settingsProvider);
    final timezoneMode =
        ref.watch(reminderTimezoneProvider).valueOrNull ??
        ReminderTimezoneMode.vietnam;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Cài đặt',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: settingsAsync.when(
          loading: () => const LoadingView(label: 'Đang tải cài đặt…'),
          error:
              (error, _) => ErrorView(
                message: 'Không tải được cài đặt: $error',
                onRetry: () => ref.invalidate(settingsProvider),
              ),
          data:
              (settings) => ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
                children: [
                  const SectionTitle(
                    title: 'Giao diện',
                    subtitle: 'Áp dụng cho toàn bộ ứng dụng',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chế độ màu',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SegmentedButton<ThemeMode>(
                            showSelectedIcon: false,
                            segments: const <ButtonSegment<ThemeMode>>[
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.system,
                                label: Text('Theo máy'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                label: Text('Sáng'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                label: Text('Tối'),
                              ),
                            ],
                            selected: <ThemeMode>{settings.themeMode},
                            onSelectionChanged: (values) {
                              _update(
                                ref,
                                settings.copyWith(themeMode: values.first),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Cỡ chữ',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Text(
                              '${(settings.fontScale * 100).round()}%',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                        Slider(
                          value: settings.fontScale,
                          min: 0.85,
                          max: 1.4,
                          divisions: 11,
                          label: '${(settings.fontScale * 100).round()}%',
                          onChanged: (value) {
                            _update(ref, settings.copyWith(fontScale: value));
                          },
                        ),
                        Text(
                          'Hỗ trợ đọc dễ hơn trên màn hình nhỏ. Một số bố cục có thể '
                          'tự điều chỉnh để tránh tràn chữ.',
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(
                    title: 'Widget màn hình chính',
                    subtitle:
                        'Xem trước, tùy chỉnh và quản lý bốn kích thước widget',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.widgets_outlined),
                      title: const Text('Widget & Preview Studio'),
                      subtitle: const Text(
                        '1×1, 2×2, 2×4, 4×4; giờ, lịch, sự kiện và lịch truyền thống',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const WidgetPreviewStudioScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(
                    title: 'Thông báo & nhắc lịch',
                    subtitle: 'Nhắc theo sự kiện đã tạo',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          title: const Text('Bật thông báo nhắc lịch'),
                          subtitle: const Text(
                            'Nhắc sinh nhật, ngày giỗ và sự kiện',
                          ),
                          value: settings.notificationsEnabled,
                          onChanged:
                              (value) => _toggleNotifications(
                                context,
                                ref,
                                settings,
                                value,
                              ),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.public_rounded),
                          title: const Text('Múi giờ nhắc lịch'),
                          subtitle: Text(
                            'Múi giờ đang dùng: ${timezoneMode.fullLabel()}',
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SegmentedButton<ReminderTimezoneMode>(
                              showSelectedIcon: false,
                              segments:
                                  const <ButtonSegment<ReminderTimezoneMode>>[
                                    ButtonSegment<ReminderTimezoneMode>(
                                      value: ReminderTimezoneMode.vietnam,
                                      label: Text('Giờ Việt Nam'),
                                    ),
                                    ButtonSegment<ReminderTimezoneMode>(
                                      value: ReminderTimezoneMode.device,
                                      label: Text('Giờ thiết bị'),
                                    ),
                                  ],
                              selected: <ReminderTimezoneMode>{timezoneMode},
                              onSelectionChanged: (values) {
                                _setReminderTimezone(
                                  ref,
                                  settings,
                                  values.first,
                                );
                              },
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                          child: Text(
                            '${timezoneMode.description} Khi đi du lịch hoặc đổi '
                            'múi giờ, nhắc lịch được tính lại theo lựa chọn này. '
                            'Ngày âm lịch đã tính, dữ liệu sự kiện và đồng bộ '
                            'E2EE giữ nguyên.',
                            style: Theme.of(
                              context,
                            ).textTheme.bodySmall?.copyWith(
                              color:
                                  Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.sync_rounded),
                          title: const Text('Đồng bộ lại nhắc lịch'),
                          subtitle: const Text(
                            'Lập lại lịch nhắc cho lần sự kiện tới',
                          ),
                          onTap: () => _reschedule(ref, settings),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(
                    title: 'Thời tiết',
                    subtitle: 'Open-Meteo miễn phí, không cần API key',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          title: const Text('Hiển thị thời tiết'),
                          subtitle: const Text(
                            'Tắt hoàn toàn nếu không muốn dùng',
                          ),
                          value: settings.weatherEnabled,
                          onChanged: (value) {
                            _update(
                              ref,
                              settings.copyWith(weatherEnabled: value),
                            );
                            ref.invalidate(weatherProvider);
                          },
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.location_on_outlined),
                          title: Text(settings.weatherLocationName),
                          subtitle: Text(
                            '${settings.weatherLatitude.toStringAsFixed(3)}, '
                            '${settings.weatherLongitude.toStringAsFixed(3)}',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap:
                              settings.weatherEnabled
                                  ? () => _pickLocation(context, ref, settings)
                                  : null,
                        ),
                        SwitchListTile.adaptive(
                          title: const Text('Dùng vị trí hiện tại'),
                          subtitle: const Text(
                            'Cần quyền vị trí khi bạn cho phép; có thể tắt bất cứ lúc nào',
                          ),
                          value: settings.weatherAutoLocation,
                          onChanged:
                              settings.weatherEnabled
                                  ? (value) => _toggleAutoLocation(
                                    context,
                                    ref,
                                    settings,
                                    value,
                                  )
                                  : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(
                    title: 'Dữ liệu & quyền riêng tư',
                    subtitle: 'Dữ liệu cá nhân lưu trên thiết bị',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.backup_outlined),
                          title: const Text('Sao lưu & khôi phục'),
                          subtitle: const Text(
                            'Xuất JSON, sao lưu mã hóa, xuất/nhập lịch .ics',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => const BackupScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(),
                        const ListTile(
                          leading: Icon(Icons.privacy_tip_outlined),
                          title: Text('Quyền riêng tư'),
                          subtitle: Text(
                            'Không yêu cầu email hoặc số điện thoại. Dữ liệu sự kiện, '
                            'ghi chú và thư viện yêu thích nằm trong SQLite trên máy. '
                            'Không tự động gửi lên Internet.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(
                    title: 'Thiết bị & đồng bộ',
                    subtitle: 'Mã hóa đầu cuối tùy chọn, không cần tài khoản',
                  ),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.cloud_outlined),
                          title: const Text('Đồng bộ Firebase (Google)'),
                          subtitle: const Text(
                            'Đăng nhập Google tùy chọn, Firestore mã hóa đầu cuối',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => const FirebaseSyncScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.devices_outlined),
                          title: const Text('Đồng bộ E2EE'),
                          subtitle: const Text(
                            'Máy chủ Cloudflare cũ: mã liên kết thiết bị và khóa khôi phục',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            Navigator.of(context).push<void>(
                              MaterialPageRoute<void>(
                                builder: (_) => const SyncScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionTitle(title: 'Giới thiệu'),
                  const SizedBox(height: 10),
                  SurfaceCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.info_outline_rounded),
                          title: const Text('Về Lịch Việt Nam Premium'),
                          subtitle: const Text('Phiên bản 1.0.0'),
                          onTap: () => _showAbout(context),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.description_outlined),
                          title: const Text('Giấy phép mã nguồn mở'),
                          onTap: () {
                            showLicensePage(
                              context: context,
                              applicationName: 'Lịch Việt Nam Premium',
                              applicationVersion: '1.0.0',
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        ),
      ),
    );
  }

  Future<void> _update(WidgetRef ref, AppSettings next) {
    return ref.read(settingsProvider.notifier).saveSettings(next);
  }

  Future<void> _toggleNotifications(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
    bool enabled,
  ) async {
    if (enabled) {
      final granted = await NotificationService.requestPermission();
      if (!granted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Chưa được cấp quyền thông báo. Bật quyền trong Cài đặt hệ thống '
                'hoặc tiếp tục dùng nhắc trong ứng dụng.',
              ),
            ),
          );
        }
        return;
      }
    }
    await _update(ref, settings.copyWith(notificationsEnabled: enabled));
    final next = settings.copyWith(notificationsEnabled: enabled);
    await ref.read(reminderSchedulerProvider).syncAll(enabled: enabled);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            next.notificationsEnabled
                ? 'Đã bật nhắc lịch.'
                : 'Đã tắt nhắc lịch.',
          ),
        ),
      );
    }
  }

  Future<void> _reschedule(WidgetRef ref, AppSettings settings) async {
    await ref
        .read(reminderSchedulerProvider)
        .syncAll(enabled: settings.notificationsEnabled);
    if (settings.notificationsEnabled) {
      await NotificationService.requestPermission();
    }
  }

  Future<void> _setReminderTimezone(
    WidgetRef ref,
    AppSettings settings,
    ReminderTimezoneMode mode,
  ) async {
    await ref.read(reminderTimezoneProvider.notifier).setMode(mode);
    await ref
        .read(reminderSchedulerProvider)
        .syncAll(enabled: settings.notificationsEnabled);
  }

  Future<void> _pickLocation(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
  ) async {
    final location = await Navigator.of(context).push<WeatherLocation>(
      MaterialPageRoute<WeatherLocation>(
        builder: (_) => const LocationSearchScreen(),
      ),
    );
    if (location == null) return;
    await _update(
      ref,
      settings.copyWith(
        weatherLocationName: location.displayName,
        weatherLatitude: location.latitude,
        weatherLongitude: location.longitude,
        weatherAutoLocation: false,
      ),
    );
    ref.invalidate(weatherProvider);
  }

  Future<void> _toggleAutoLocation(
    BuildContext context,
    WidgetRef ref,
    AppSettings settings,
    bool enabled,
  ) async {
    if (!enabled) {
      await _update(ref, settings.copyWith(weatherAutoLocation: false));
      return;
    }
    try {
      final location = await LocationService().currentLocation();
      await _update(
        ref,
        settings.copyWith(
          weatherLocationName: location.name,
          weatherLatitude: location.latitude,
          weatherLongitude: location.longitude,
          weatherAutoLocation: true,
        ),
      );
      ref.invalidate(weatherProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'Lịch Việt Nam Premium',
      applicationVersion: '1.0.0',
      applicationLegalese:
          'Lịch âm dương 1800–2199, lịch vạn niên, sự kiện, văn khấn, thời tiết '
          'và đồng bộ E2EE tùy chọn. Dữ liệu tín ngưỡng mang tính tham khảo.',
    );
  }
}
