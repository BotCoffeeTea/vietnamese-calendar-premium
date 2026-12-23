import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/widget_models.dart';

/// Cầu nối dữ liệu giữa Flutter và widget native (Android/iOS).
abstract class WidgetBridge {
  Future<void> writeProfiles(Map<String, WidgetConfig> profiles);

  Future<void> writePayload(WidgetPayload payload);

  Future<void> requestUpdate();

  Future<void> saveInstanceConfig(
    String instanceId,
    WidgetConfig config,
  );

  Future<List<WidgetInstanceInfo>> getInstances();

  Future<Map<String, WidgetConfig>> getInstanceConfigs();
}

/// Cài đặt mặc định qua MethodChannel; lỗi thiếu plugin không làm hỏng ứng dụng.
class MethodChannelWidgetBridge implements WidgetBridge {
  const MethodChannelWidgetBridge();

  static const MethodChannel _channel = MethodChannel(
    'vietnamese_calendar_premium/widget_bridge',
  );

  @override
  Future<void> writeProfiles(Map<String, WidgetConfig> profiles) async {
    final encoded = <String, Object?>{};
    for (final entry in profiles.entries) {
      encoded[entry.key] = entry.value.toJson();
    }
    await _invoke('writeProfiles', <String, Object?>{
      'profiles': jsonEncode(encoded),
    });
  }

  @override
  Future<void> writePayload(WidgetPayload payload) async {
    await _invoke('writePayload', <String, Object?>{
      'payload': payload.toJsonString(),
    });
  }

  @override
  Future<void> requestUpdate() async {
    await _invoke('requestUpdate');
  }

  @override
  Future<void> saveInstanceConfig(
    String instanceId,
    WidgetConfig config,
  ) async {
    await _invoke('setInstanceConfig', <String, Object?>{
      'id': instanceId,
      'config': config.toJsonString(),
    });
  }

  @override
  Future<List<WidgetInstanceInfo>> getInstances() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('getInstances');
      if (raw is! List<Object?>) return const <WidgetInstanceInfo>[];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(
            (item) => WidgetInstanceInfo.fromJson(
              item.map(
                (key, value) => MapEntry(key.toString(), value),
              ),
            ),
          )
          .where((item) => item.id.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return const <WidgetInstanceInfo>[];
    }
  }

  @override
  Future<Map<String, WidgetConfig>> getInstanceConfigs() async {
    try {
      final raw = await _channel.invokeMethod<Object?>('getInstanceConfigs');
      if (raw is! Map<Object?, Object?>) return const <String, WidgetConfig>{};
      final result = <String, WidgetConfig>{};
      for (final entry in raw.entries) {
        final value = entry.value;
        if (value is! String || value.trim().isEmpty) continue;
        try {
          final decoded = jsonDecode(value);
          if (decoded is Map<Object?, Object?>) {
            result[entry.key.toString()] = WidgetConfig.fromJson(
              decoded.map(
                (key, item) => MapEntry(key.toString(), item),
              ),
            );
          }
        } catch (_) {
          // Bỏ qua cấu hình instance hỏng.
        }
      }
      return result;
    } catch (_) {
      return const <String, WidgetConfig>{};
    }
  }

  Future<void> _invoke(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // Widget native chưa có trên nền tảng đang chạy.
    } on PlatformException {
      // Lỗi cầu nối widget không được chặn ứng dụng lịch.
    }
  }
}
