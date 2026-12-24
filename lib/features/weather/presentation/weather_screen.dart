import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/widgets/surface_card.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/weather_models.dart';

class WeatherScreen extends ConsumerWidget {
  const WeatherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? AppSettings.defaults;
    final weather = ref.watch(weatherProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thời tiết'),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            onPressed: () => ref.invalidate(weatherProvider),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child:
            !settings.weatherEnabled
                ? const EmptyState(
                  icon: Icons.cloud_off_outlined,
                  title: 'Thời tiết đang tắt',
                  message:
                      'Bật thời tiết trong Cài đặt để xem thông tin thời tiết '
                      'tại vị trí đã chọn. Lịch và sự kiện không bị ảnh hưởng.',
                )
                : weather.when(
                  loading:
                      () => const LoadingView(label: 'Đang tải thời tiết…'),
                  error:
                      (error, _) => ErrorView(
                        message: 'Không tải được thời tiết: $error',
                        onRetry: () => ref.invalidate(weatherProvider),
                      ),
                  data: (data) {
                    if (data == null) {
                      return const EmptyState(
                        icon: Icons.location_off_outlined,
                        title: 'Chưa có dữ liệu thời tiết',
                        message:
                            'Kiểm tra vị trí trong Cài đặt hoặc thử lại khi '
                            'có kết nối Internet.',
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                      children: [
                        _CurrentWeatherCard(data: data),
                        const SizedBox(height: 18),
                        if (data.daily.isNotEmpty) ...[
                          const SectionTitle(
                            title: 'Dự báo 7 ngày',
                            subtitle:
                                'Nhiệt độ cao nhất và thấp nhất theo giờ Việt Nam',
                          ),
                          const SizedBox(height: 10),
                          SurfaceCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            child: Column(
                              children: [
                                for (final day in data.daily)
                                  _ForecastRow(day: day),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                        ],
                        SurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nguồn dữ liệu',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Open-Meteo (miễn phí, không cần API key). Ứng dụng '
                                'lưu cache thời tiết trên thiết bị để vẫn xem được '
                                'khi mất mạng. Không tự động nâng cấp dịch vụ trả phí.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              if (data.isStale) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Đang hiển thị dữ liệu đã lưu. Kết nối lại để cập nhật.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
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
}

class _CurrentWeatherCard extends StatelessWidget {
  const _CurrentWeatherCard({required this.data});

  final WeatherData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final onHero = scheme.onPrimary;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary,
            Color.lerp(scheme.primary, const Color(0xFF14B8A6), 0.7) ??
                const Color(0xFF14B8A6),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data.locationName,
                  style: theme.textTheme.titleLarge?.copyWith(color: onHero),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: onHero.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  data.isStale ? 'Cache' : 'Trực tuyến',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: onHero,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                _weatherIcon(data.current.weatherCode),
                size: 64,
                color: onHero,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${data.current.temperatureC.round()}°C',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: onHero,
                        fontSize: 58,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.current.description,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: onHero,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _WeatherMetric(
                icon: Icons.thermostat_outlined,
                label: 'Cảm giác',
                value: '${data.current.feelsLikeC.round()}°C',
              ),
              _WeatherMetric(
                icon: Icons.water_drop_outlined,
                label: 'Độ ẩm',
                value: '${data.current.humidityPercent}%',
              ),
              _WeatherMetric(
                icon: Icons.air_rounded,
                label: 'Gió',
                value: '${data.current.windSpeedKmh.round()} km/h',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Cập nhật: ${_formatDateTime(data.fetchedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: onHero.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherMetric extends StatelessWidget {
  const _WeatherMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onHero = theme.colorScheme.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: onHero.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: onHero),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: onHero.withValues(alpha: 0.85),
                ),
              ),
              Text(
                value,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: onHero,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ForecastRow extends StatelessWidget {
  const _ForecastRow({required this.day});

  final DailyForecast day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _weekdayLabel(day.date.weekday),
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  '${day.date.day.toString().padLeft(2, '0')}/'
                  '${day.date.month.toString().padLeft(2, '0')}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Icon(_weatherIcon(day.weatherCode), size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(day.description, style: theme.textTheme.bodySmall),
          ),
          Text(
            '${day.maxTemperatureC.round()}° / ${day.minTemperatureC.round()}°',
            style: theme.textTheme.labelLarge,
          ),
        ],
      ),
    );
  }

  String _weekdayLabel(int weekday) {
    const labels = <String>[
      'Thứ Hai',
      'Thứ Ba',
      'Thứ Tư',
      'Thứ Năm',
      'Thứ Sáu',
      'Thứ Bảy',
      'Chủ nhật',
    ];
    return labels[(weekday - 1).clamp(0, 6).toInt()];
  }
}

IconData _weatherIcon(int code) {
  if (code == 0) return Icons.wb_sunny_outlined;
  if (code <= 3) return Icons.cloud_outlined;
  if (code == 45 || code == 48) return Icons.cloud_queue_rounded;
  if (code >= 51 && code <= 57) return Icons.grain_rounded;
  if (code >= 61 && code <= 67) return Icons.water_drop_outlined;
  if (code >= 71 && code <= 77) return Icons.ac_unit_rounded;
  if (code >= 80 && code <= 82) return Icons.cloud_outlined;
  if (code >= 95) return Icons.bolt_rounded;
  return Icons.cloud_queue_rounded;
}

String _formatDateTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  final month = value.month.toString().padLeft(2, '0');
  return '$hour:$minute $day/$month/${value.year}';
}
