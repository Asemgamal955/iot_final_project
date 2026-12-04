import 'package:flutter/material.dart';
import '../widgets/live_value.dart';
import '../widgets/section_card.dart';

// Allow for the ESP32 to upload the four modules over a slow connection.
bool isOnline(Object lastSeen, {num serverOffsetMs = 0, int? nowMs}) {
  if (lastSeen is! num) return false;
  final age = (nowMs ?? DateTime.now().millisecondsSinceEpoch) + serverOffsetMs - lastSeen;
  return age >= -5000 && age <= 45000;
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  Widget _statusChip(String label, String module) => StreamBuilder<int>(
        stream: Stream.periodic(const Duration(seconds: 5), (i) => i),
        builder: (context, _) => LiveValue(
          path: '.info/connected',
          builder: (connected) {
            if (connected != true) return Chip(label: Text('$label: Connection lost'));
            return LiveValue(
              path: '.info/serverTimeOffset',
              builder: (offset) => LiveValue(
                path: 'devices/$module/status/lastSeen',
                builder: (v) {
                  final on = isOnline(v, serverOffsetMs: offset is num ? offset : 0);
                  return Chip(
                    avatar: Icon(Icons.circle, size: 12, color: on ? Colors.green : Colors.red),
                    label: Text('$label: ${on ? "Online" : "Offline"}'),
                  );
                },
              ),
            );
          },
        ),
      );

  Widget _slotTile(String name, bool occupied) {
    final color = occupied ? Colors.red : Colors.green;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Icon(Icons.directions_car, size: 36, color: color),
          const SizedBox(height: 4),
          Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(occupied ? 'Occupied' : 'Free', style: TextStyle(color: color)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return ListView(padding: const EdgeInsets.all(16), children: [
      // Fire alert banner (only visible when fireAlert is true)
      LiveValue(
        path: 'devices/safety_module/sensors/fireAlert',
        builder: (v) => v == true
            ? Card(
                color: cs.errorContainer,
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  leading: Icon(Icons.local_fire_department,
                      color: cs.error, size: 36),
                  title: Text('Fire / smoke detected!',
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: cs.onErrorContainer)),
                  subtitle: Text('Check the garage immediately',
                      style: TextStyle(color: cs.onErrorContainer)),
                ),
              )
            : const SizedBox.shrink(),
      ),

      SectionCard(
        title: 'Modules',
        icon: Icons.memory,
        child: Wrap(spacing: 8, runSpacing: 4, children: [
          _statusChip('Slots', 'slots_module'),
          _statusChip('Gate', 'gate_module'),
          _statusChip('Safety', 'safety_module'),
          _statusChip('Temperature', 'temperature_module'),
          _statusChip('Lights', 'lighting_module'),
        ]),
      ),

      SectionCard(
        title: 'Parking slots',
        icon: Icons.local_parking,
        child: LiveValue(
          path: 'devices/slots_module/sensors',
          builder: (data) {
            final m = data as Map;
            final slots = ['slot1', 'slot2', 'slot3'];
            if (slots.any((k) => m[k] is! bool)) {
              return const Text('Parking status unavailable');
            }
            final free = slots.where((k) => m[k] == false).length;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('$free of ${slots.length} free', style: text.titleLarge),
                const SizedBox(width: 12),
                if (free == 0)
                  Chip(
                    label: const Text('Garage full'),
                    backgroundColor: cs.errorContainer,
                  ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                for (final k in slots) _slotTile(k.toUpperCase(), m[k] == true),
              ]),
            ]);
          },
        ),
      ),

      SectionCard(
        title: 'Incoming car',
        icon: Icons.social_distance,
        child: LiveValue(
          path: 'devices/gate_module/sensors/distance',
          builder: (v) => Text('$v cm', style: text.headlineMedium),
        ),
      ),

      SectionCard(
        title: 'Temperature',
        icon: Icons.thermostat,
        child: LiveValue(
          path: 'devices/temperature_module/status',
          builder: (v) {
            if (v is! Map || v['valid'] != true || v['temperatureC'] is! num) {
              return const Text('Temperature unavailable');
            }
            final temperature = (v['temperatureC'] as num).toDouble();
            return Text('${temperature.toStringAsFixed(1)} °C${v['high'] == true ? ' — above threshold' : ''}',
                style: text.titleLarge);
          },
        ),
      ),
      SectionCard(
        title: 'Gas sensor',
        icon: Icons.cloud,
        child: LiveValue(
          path: 'devices/safety_module/sensors/fireAlert',
          builder: (v) => Text(v == true ? 'Gas detected' : 'No gas alert', style: text.titleLarge),
        ),
      ),
      SectionCard(
        title: 'Gate', icon: Icons.door_sliding,
        child: LiveValue(path: 'devices/gate_module/status/position',
          builder: (v) => Text('Commanded position: $v')),
      ),
      SectionCard(
        title: 'Motion', icon: Icons.directions_walk,
        child: LiveValue(path: 'devices/lighting_module/status/motion',
          builder: (v) => Text(v is! bool ? 'Motion unavailable' : v ? 'Motion detected' : 'No motion')),
      ),
      SectionCard(
        title: 'Lighting', icon: Icons.lightbulb,
        child: LiveValue(path: 'devices/lighting_module/status/lightOn',
          builder: (v) => Text(v == true ? 'On' : 'Off')),
      ),
    ]);
  }
}
