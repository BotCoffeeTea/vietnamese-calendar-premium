import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'features/events/data/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NotificationService.init();
  } catch (_) {
    // Thông báo là tính năng bổ trợ; lỗi khởi tạo không được chặn lịch.
  }
  runApp(const ProviderScope(child: LichVietApp()));
}
