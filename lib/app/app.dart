import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../features/firebase_sync/presentation/firebase_sync_auto_sync.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/presentation/settings_controller.dart';
import 'app_shell.dart';

class LichVietApp extends ConsumerStatefulWidget {
  const LichVietApp({super.key});

  @override
  ConsumerState<LichVietApp> createState() => _LichVietAppState();
}

class _LichVietAppState extends ConsumerState<LichVietApp>
    with WidgetsBindingObserver {
  int _timezoneOffsetMinutes = 0;

  @override
  void initState() {
    super.initState();
    _timezoneOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleReminders();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    if (offset == _timezoneOffsetMinutes) return;
    // Thiết bị vừa đổi múi giờ hoặc đi du lịch: lập lại giờ nhắc theo lựa
    // chọn “Giờ Việt Nam” hoặc “Giờ thiết bị”.
    _timezoneOffsetMinutes = offset;
    _scheduleReminders(notifyLocalChange: true);
  }

  Future<void> _scheduleReminders({bool notifyLocalChange = false}) async {
    try {
      final settings = await ref.read(settingsProvider.future);
      final scheduler = ref.read(reminderSchedulerProvider);
      await scheduler.syncAll(
        enabled: settings.notificationsEnabled,
        notifyChange: notifyLocalChange,
      );
    } catch (_) {
      // Nhắc lịch không được làm hỏng khởi động ứng dụng.
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? AppSettings.defaults;

    return MaterialApp(
      title: 'Lịch Việt Nam Premium',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      locale: const Locale('vi'),
      supportedLocales: const <Locale>[Locale('vi'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(settings.fontScale),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const FirebaseSyncAutoSync(child: AppShell()),
    );
  }
}
