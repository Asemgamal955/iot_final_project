import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../theme.dart';
import 'dashboard_screen.dart';
import 'controls_screen.dart';
import 'settings_screen.dart';
import 'analytics_screen.dart';
import 'schedule_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final isAdmin = AuthService.instance.isAdmin;

    // Everyone gets 3 tabs; admins get 2 extra
    final pages = <Widget>[
      const DashboardScreen(),
      const ControlsScreen(),
      const SettingsScreen(),
      if (isAdmin) const AnalyticsScreen(),
      if (isAdmin) const ScheduleScreen(),
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(icon: Icon(Icons.dashboard), label: 'Dashboard'),
      const NavigationDestination(icon: Icon(Icons.toggle_on), label: 'Controls'),
      const NavigationDestination(icon: Icon(Icons.tune), label: 'Settings'),
      if (isAdmin)
        const NavigationDestination(icon: Icon(Icons.show_chart), label: 'Analytics'),
      if (isAdmin)
        const NavigationDestination(icon: Icon(Icons.schedule), label: 'Schedule'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          const Text('Smart Garage'),
          if (isAdmin) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('ADMIN',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: cs.onPrimaryContainer)),
            ),
          ],
        ]),
        actions: [
          IconButton(
            tooltip: isDark ? 'Light mode' : 'Dark mode',
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () =>
                themeMode.value = isDark ? ThemeMode.light : ThemeMode.dark,
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: () => AuthService.instance.logout(),
          ),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: destinations,
      ),
    );
  }
}