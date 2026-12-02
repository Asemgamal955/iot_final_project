import 'package:flutter/material.dart';
import '../widgets/live_value.dart';
import '../widgets/section_card.dart';

class ControlsScreen extends StatelessWidget {
  const ControlsScreen({super.key});

  Widget _switch(String title, IconData icon, String path) => LiveValue(
        path: path,
        builder: (v) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(icon),
          title: Text(title),
          value: v == true,
          // Writes the command; the switch updates from the stream
          onChanged: null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Controls will be enabled after the hardware is configured.'),
      SectionCard(
        title: 'Gate',
        icon: Icons.door_sliding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LiveValue(
            path: 'devices/gate_module/commands/gate',
            builder: (v) => Text('Current command: $v'),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.lock_open),
                label: const Text('Open'),
                onPressed: null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.lock),
                label: const Text('Close'),
                onPressed: null,
              ),
            ),
          ]),
        ]),
      ),
      SectionCard(
        title: 'Devices',
        icon: Icons.power_settings_new,
        child: Column(children: [
          _switch('Lights', Icons.lightbulb,
              'devices/lighting_module/commands/light'),
          _switch('Buzzer', Icons.volume_up,
              'devices/safety_module/commands/buzzer'),
        ]),
      ),
    ]);
  }
}
