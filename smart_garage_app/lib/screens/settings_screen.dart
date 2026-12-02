import 'package:flutter/material.dart';
import '../widgets/live_value.dart';
import '../widgets/section_card.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      SectionCard(
        title: 'Automation rules',
        icon: Icons.auto_mode,
        child: Column(children: [
          const _ThresholdTile(
            title: 'Smoke threshold',
            path: 'devices/safety_module/settings/smokeThreshold',
            min: 100,
            max: 800,
          ),
          const _ThresholdTile(
            title: 'Car detect distance (cm)',
            path: 'devices/gate_module/settings/detectDistance',
            min: 10,
            max: 100,
          ),
          LiveValue(
            path: 'devices/gate_module/settings/autoMode',
            builder: (v) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Automatic gate mode'),
              subtitle: const Text('Open the gate when a car arrives and a slot is free'),
              value: v == true,
              onChanged: null,
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _ThresholdTile extends StatefulWidget {
  final String title, path;
  final double min, max;
  const _ThresholdTile(
      {required this.title,
      required this.path,
      required this.min,
      required this.max});
  @override
  State<_ThresholdTile> createState() => _ThresholdTileState();
}

class _ThresholdTileState extends State<_ThresholdTile> {
  double? _value; // local value while dragging

  @override
  Widget build(BuildContext context) {
    return LiveValue(
      path: widget.path,
      builder: (stored) {
        final current = (_value ?? (stored as num).toDouble())
            .clamp(widget.min, widget.max);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.title}: ${current.round()}'),
          Slider(
            value: current,
            min: widget.min,
            max: widget.max,
            onChanged: null,
            // Write only when the user lifts their finger
          ),
        ]);
      },
    );
  }
}
