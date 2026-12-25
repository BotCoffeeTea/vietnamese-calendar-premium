import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/widget/data/widget_bridge.dart';
import '../../features/widget/data/widget_config_store.dart';
import '../../features/widget/data/widget_update_manager.dart';

final widgetConfigStoreProvider = Provider<WidgetConfigStore>((ref) {
  return WidgetConfigStore();
});

final widgetBridgeProvider = Provider<WidgetBridge>((ref) {
  return const MethodChannelWidgetBridge();
});

final widgetUpdateManagerProvider = Provider<WidgetUpdateManager>((ref) {
  return WidgetUpdateManager(
    bridge: ref.watch(widgetBridgeProvider),
    configStore: ref.watch(widgetConfigStoreProvider),
  );
});
