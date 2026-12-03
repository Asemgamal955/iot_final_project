import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/auth_service.dart';
import '../services/garage_service.dart';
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
  bool _gasAlert = false;
  StreamSubscription<Object?>? _gasSubscription;

  @override
  void initState() {
    super.initState();
    _gasSubscription = GarageService.instance
        .watch('devices/safety_module/sensors/fireAlert')
        .listen((value) {
      if (!mounted || value is! bool) return;
      final newlyDetected = value && !_gasAlert;
      setState(() => _gasAlert = value);
      if (newlyDetected && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        // Android's Flutter SystemSoundType.alert is not implemented, so play
        // the device's notification tone through the Android platform channel.
        const MethodChannel('smart_garage/alerts').invokeMethod<void>('playGasAlert')
            .catchError((Object _) {});
      }
    }, onError: (_) {
      // An unavailable connection must not be treated as an all-clear.
    });
  }

  @override
  void dispose() {
    _gasSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final isAdmin = AuthService.instance.isAdmin;

    // Normal users only get the dashboard; admins get every screen.
    // Keep `pages` and `destinations` in the same order.
    final pages = <Widget>[
      const DashboardScreen(),
      if (isAdmin) ...[
        const ControlsScreen(),
        const SettingsScreen(),
        const AnalyticsScreen(),
        const ScheduleScreen(),
      ],
    ];
    final destinations = <NavigationDestination>[
      const NavigationDestination(icon: Icon(Icons.dashboard), label: 'Dashboard'),
      if (isAdmin) ...[
        const NavigationDestination(icon: Icon(Icons.toggle_on), label: 'Controls'),
        const NavigationDestination(icon: Icon(Icons.tune), label: 'Settings'),
        const NavigationDestination(icon: Icon(Icons.show_chart), label: 'Analytics'),
        const NavigationDestination(icon: Icon(Icons.schedule), label: 'Schedule'),
      ],
    ];

    // Safety: if the role changed and the old index no longer exists, go back to the dashboard
    final index = _index < pages.length ? _index : 0;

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
      body: Column(children: [
        if (_gasAlert)
          Container(
            width: double.infinity,
            color: cs.errorContainer,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(children: [
              Icon(Icons.warning_amber_rounded, color: cs.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(child: Text('Gas or smoke detected — check the garage!',
                  style: TextStyle(color: cs.onErrorContainer, fontWeight: FontWeight.bold))),
            ]),
          ),
        Expanded(child: pages[index]),
      ]),
      // NavigationBar needs at least 2 destinations, so normal users (1 page) get no bar
      bottomNavigationBar: destinations.length > 1
          ? NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: destinations,
      )
          : null,
    );
  }
}
