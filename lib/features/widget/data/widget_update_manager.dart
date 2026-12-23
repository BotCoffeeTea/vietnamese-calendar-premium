import '../../calendar/domain/lich_phap_catalog.dart';
import '../../events/domain/event_models.dart';
import '../data/widget_bridge.dart';
import '../data/widget_config_store.dart';
import '../domain/widget_data_provider.dart';
import '../domain/widget_models.dart';

/// Quản lý việc tạo dữ liệu và yêu cầu native làm mới widget.
///
/// Không chạy nền liên tục; chỉ tính lại khi ứng dụng có thay đổi hoặc được
/// gọi làm mới, còn native tự tuân thủ giới hạn cập nhật của hệ điều hành.
class WidgetUpdateManager {
  WidgetUpdateManager({
    required this.bridge,
    required this.configStore,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final WidgetBridge bridge;
  final WidgetConfigStore configStore;
  final DateTime Function() _clock;

  Future<void> refresh({
    required List<AppEvent> events,
    LichPhapCatalog? catalog,
    bool requestUpdate = true,
  }) async {
    final profiles = await configStore.loadAll();
    final payload = WidgetDataProvider(catalog: catalog).build(
      events: events,
      now: _clock(),
    );
    await bridge.writeProfiles(profiles);
    await bridge.writePayload(payload);
    if (requestUpdate) {
      await bridge.requestUpdate();
    }
  }

  Future<void> saveConfig(WidgetConfig config, {String? instanceId}) async {
    await configStore.saveProfile(config);
    if (instanceId != null && instanceId.isNotEmpty) {
      await bridge.saveInstanceConfig(instanceId, config);
    }
  }
}
