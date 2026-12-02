import 'package:flutter/material.dart';
import '../widgets/live_value.dart';
import '../widgets/section_card.dart';

// Online if the module reported within the last 15 seconds
bool isOnline(Object lastSeen) {
  if (lastSeen is! int) return false;
  final age = DateTime.now().millisecondsSinceEpoch - lastSeen;
  return age >= 0 && age <= 15000;
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  Widget _statusChip(String label, String module) => LiveValue(
        path: 'devices/$module/status/lastSeen',
        builder: (v) {
          final on = isOnline(v);
          return Chip(
            avatar: Icon(Icons.circle,
                size: 12, color: on ? Colors.green : Colors.red),
            label: Text('$label: ${on ? "Online" : "Offline"}'),
          );
        },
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
            final free = slots.where((k) => m[k] != true).length;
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
        title: 'Smoke level',
        icon: Icons.cloud,
        child: LiveValue(
          path: 'devices/safety_module/sensors/smoke',
          builder: (v) {
            final smoke = (v as num).toDouble();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${smoke.round()}', style: text.headlineMedium),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (smoke / 800).clamp(0.0, 1.0).toDouble(),
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
            ]);
          },
        ),
      ),
    ]);
  }
}
