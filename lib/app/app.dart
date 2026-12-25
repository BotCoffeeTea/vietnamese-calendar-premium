import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/local_data_change_notifier.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import '../features/calendar/domain/calendar_view_mode.dart';
import '../features/calendar/domain/lich_phap_catalog.dart';
import '../features/calendar/domain/solar_date.dart';
import '../features/calendar/presentation/day_detail_screen.dart';
import '../features/firebase_sync/presentation/firebase_sync_auto_sync.dart';
import '../features/settings/domain/app_settings.dart';
import '../features/settings/presentation/settings_controller.dart';
import '../features/widget/domain/widget_deep_link.dart';
import '../features/widget/presentation/widget_preview_studio_screen.dart';
import 'app_shell.dart';

class LichVietApp extends ConsumerStatefulWidget {
  const LichVietApp({super.key});

  @override
  ConsumerState<LichVietApp> createState() => _LichVietAppState();
}

class _LichVietAppState extends ConsumerState<LichVietApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  int _timezoneOffsetMinutes = 0;
  Timer? _widgetSyncTimer;
  StreamSubscription<void>? _widgetDataSubscription;

  @override
  void initState() {
    super.initState();
    _timezoneOffsetMinutes = DateTime.now().timeZoneOffset.inMinutes;
    WidgetsBinding.instance.addObserver(this);
    _widgetDataSubscription = LocalDataChangeNotifier.instance.stream.listen((
      _,
    ) {
      _scheduleWidgetSync();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleReminders();
      _syncWidgets();
    });
  }

  @override
  void dispose() {
    _widgetSyncTimer?.cancel();
    _widgetDataSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _scheduleWidgetSync();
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

  void _scheduleWidgetSync() {
    _widgetSyncTimer?.cancel();
    _widgetSyncTimer = Timer(const Duration(milliseconds: 400), () {
      _syncWidgets();
    });
  }

  Future<void> _syncWidgets() async {
    if (!mounted) return;
    try {
      final events = await ref.read(eventRepositoryProvider).getAll();
      LichPhapCatalog? catalog;
      try {
        catalog = await ref.read(lichPhapCatalogProvider.future);
      } catch (_) {
        catalog = null;
      }
      await ref
          .read(widgetUpdateManagerProvider)
          .refresh(events: events, catalog: catalog, requestUpdate: true);
    } catch (_) {
      // Lỗi đồng bộ widget không được làm hỏng ứng dụng lịch.
    }
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    final link = WidgetDeepLink.parse(settings.name);
    if (link == null) {
      return MaterialPageRoute<void>(
        builder: (_) => const AppShell(),
        settings: settings,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyWidgetDeepLinkState(link);
    });
    switch (link.kind) {
      case WidgetDeepLinkKind.day:
        final date = link.date;
        if (date == null) {
          return MaterialPageRoute<void>(
            builder: (_) => const AppShell(),
            settings: settings,
          );
        }
        return MaterialPageRoute<void>(
          builder: (_) => DayDetailScreen(date: date),
          settings: settings,
        );
      case WidgetDeepLinkKind.preview:
        return MaterialPageRoute<void>(
          builder: (_) => const WidgetPreviewStudioScreen(),
          settings: settings,
        );
      case WidgetDeepLinkKind.events:
      case WidgetDeepLinkKind.month:
        return PageRouteBuilder<void>(
          opaque: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, __, ___) => const SizedBox.shrink(),
          settings: settings,
        );
    }
  }

  void _applyWidgetDeepLinkState(WidgetDeepLink link) {
    if (!mounted) return;
    final navigator = _navigatorKey.currentState;
    switch (link.kind) {
      case WidgetDeepLinkKind.day:
        final date = link.date;
        if (date == null) return;
        ref.read(selectedDateProvider.notifier).state = date;
        ref.read(appTabIndexProvider.notifier).state = 0;
        ref.read(calendarViewModeProvider.notifier).state =
            CalendarViewMode.month;
        break;
      case WidgetDeepLinkKind.events:
        ref.read(appTabIndexProvider.notifier).state = 1;
        navigator?.popUntil((route) => route.isFirst);
        break;
      case WidgetDeepLinkKind.month:
        final date = link.date ?? SolarDate.fromDateTime(DateTime.now());
        ref.read(selectedDateProvider.notifier).state = SolarDate(
          year: date.year,
          month: date.month,
          day: 1,
        );
        ref.read(calendarViewModeProvider.notifier).state =
            CalendarViewMode.month;
        ref.read(appTabIndexProvider.notifier).state = 0;
        navigator?.popUntil((route) => route.isFirst);
        break;
      case WidgetDeepLinkKind.preview:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(settingsProvider).valueOrNull ?? AppSettings.defaults;
    ref.listen<AsyncValue<AppSettings>>(settingsProvider, (previous, next) {
      _scheduleWidgetSync();
    });

    return MaterialApp(
      title: 'Lịch Việt Nam Premium',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      onGenerateRoute: _onGenerateRoute,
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
