import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
import 'app_navigation_bar.dart';
import '../features/calendar/presentation/calendar_screen.dart';
import '../features/calendar/presentation/home_dashboard_screen.dart';
import '../features/events/presentation/events_screen.dart';
import '../features/prayer_library/presentation/prayer_list_screen.dart';
import '../features/settings/presentation/settings_screen.dart';

class AppShell extends ConsumerWidget {
  const AppShell({super.key});
  static const List<Widget> _pages = <Widget>[
    HomeDashboardScreen(),
    CalendarScreen(),
    EventsScreen(),
    PrayerListScreen(),
    SettingsScreen(),
  ];
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(appTabIndexProvider).clamp(0, 4);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: IndexedStack(index: index, children: _pages),
      bottomNavigationBar: AppNavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) =>
            ref.read(appTabIndexProvider.notifier).state = value,
      ),
    );
  }
}
