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

class _LichVietAppState extends ConsumerState<LichVietApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleReminders();
    });
  }

  Future<void> _scheduleReminders() async {
    try {
      final settings = await ref.read(settingsProvider.future);
      await ref.read(reminderSchedulerProvider).syncAll(
            enabled: settings.notificationsEnabled,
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
      supportedLocales: const <Locale>[
        Locale('vi'),
        Locale('en'),
      ],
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
