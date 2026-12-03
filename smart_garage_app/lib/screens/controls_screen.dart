import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import '../services/garage_service.dart';
import '../widgets/live_value.dart';
import '../widgets/section_card.dart';

class ControlsScreen extends StatelessWidget {
  const ControlsScreen({super.key});

  String _errorMessage(Object error) {
    if (error is PermissionDeniedException) return 'Sign in as the admin to use controls.';
    if (error is TimeoutException) return 'Firebase connection timed out. Check the internet.';
    if (error is StateError) return error.message;
    if (error is FirebaseException && error.code == 'permission-denied') {
      return 'Firebase denied this command. Check the admin account and rules.';
    }
    return 'Could not send the command. Check the connection and try again.';
  }

  Future<void> _gateRequest(BuildContext context, String action) async {
    try {
      await GarageService.instance.write('devices/gate_module/commands/manualRequest', action);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request sent; waiting for the ESP32 to update its status.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errorMessage(error))));
      }
    }
  }

  Widget _lightSwitch() => StreamBuilder<Object?>(
        stream: GarageService.instance.watch('devices/lighting_module/commands/light'),
        builder: (context, snapshot) => SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.lightbulb),
          title: const Text('Keep lights on'),
          subtitle: const Text('Motion can also turn the lights on.'),
          value: snapshot.data == true,
          onChanged: snapshot.hasError ? null : (value) async {
            try {
              await GarageService.instance.write('devices/lighting_module/commands/light', value);
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(_errorMessage(error))));
              }
            }
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Open holds the gate open. Close returns it to automatic mode. Check the gate path before closing.'),
      SectionCard(
        title: 'Gate',
        icon: Icons.door_sliding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          LiveValue(
            path: 'devices/gate_module/status',
            builder: (v) {
              if (v is! Map) return const Text('Gate status unavailable');
              final result = v['lastCommandResult'];
              final message = switch (result) {
                'opened' => 'Open and held until a close request.',
                'closed' => 'Close command applied; automatic mode resumed.',
                'blocked' => 'Close refused: approach sensor blocked or unavailable.',
                'storage_error' => 'Gate mode could not be saved on the ESP32.',
                _ => 'Gate response not yet available.',
              };
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Commanded position: ${v['position'] ?? 'unknown'}'),
                Text(message),
              ]);
            },
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.lock_open),
                label: const Text('Open'),
                onPressed: () => _gateRequest(context, 'OPEN'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.lock),
                label: const Text('Close'),
                onPressed: () => _gateRequest(context, 'CLOSE'),
              ),
            ),
          ]),
        ]),
      ),
      SectionCard(
        title: 'Devices',
        icon: Icons.power_settings_new,
        child: Column(children: [
          _lightSwitch(),
          const Text('The gas buzzer is controlled locally.'),
        ]),
      ),
    ]);
  }
}
