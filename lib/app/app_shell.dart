import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart';
import '../core/theme/app_theme.dart';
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
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          border: Border(top: BorderSide(color: scheme.outlineVariant, width: .7))),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) =>
            ref.read(appTabIndexProvider.notifier).state = value,
          destinations: const <NavigationDestination>[
            NavigationDestination(icon: Icon(Icons.wb_twilight_outlined),
              selectedIcon: Icon(Icons.wb_twilight_rounded), label: 'Hôm nay'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded), label: 'Lịch'),
            NavigationDestination(icon: Icon(Icons.event_outlined),
              selectedIcon: Icon(Icons.event_rounded), label: 'Sự kiện'),
            NavigationDestination(icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded), label: 'Văn khấn'),
            NavigationDestination(icon: Icon(Icons.account_circle_outlined),
              selectedIcon: Icon(Icons.account_circle_rounded), label: 'Cài đặt'),
          ],
        )),
    );
  }
}
