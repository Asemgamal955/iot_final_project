import 'package:flutter/material.dart';
import '../services/garage_service.dart';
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
          const Text('The gas sensor reports a digital alert; its threshold is set on the sensor module.'),
          const _ThresholdTile(
            title: 'Car detect distance (cm)',
            path: 'devices/gate_module/settings/detectDistance',
            min: 3,
            max: 100,
            defaultValue: 12,
            unit: 'cm',
          ),
          const _ThresholdTile(
            title: 'Temperature alarm threshold',
            path: 'devices/temperature_module/settings/thresholdC',
            min: 30,
            max: 100,
            defaultValue: 35,
            unit: '°C',
          ),
        ]),
      ),
    ]);
  }
}

class _ThresholdTile extends StatefulWidget {
  final String title, path;
  final double min, max, defaultValue;
  final String unit;
  const _ThresholdTile(
      {required this.title,
      required this.path,
      required this.min,
      required this.max,
      required this.defaultValue,
      required this.unit});
  @override
  State<_ThresholdTile> createState() => _ThresholdTileState();
}

class _ThresholdTileState extends State<_ThresholdTile> {
  double? _value; // local value while dragging
  late final Stream<Object?> _stream = GarageService.instance.watch(widget.path);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Object?>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Could not load setting');
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const CircularProgressIndicator();
        }
        final stored = snapshot.data;
        final current = (_value ?? (stored is num ? stored.toDouble() : widget.defaultValue))
            .clamp(widget.min, widget.max);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${widget.title}: ${current.round()} ${widget.unit}${stored == null ? ' (default)' : ''}'),
          Slider(
            value: current,
            min: widget.min,
            max: widget.max,
            onChanged: (value) => setState(() => _value = value),
            onChangeEnd: (value) async {
              try {
                await GarageService.instance.write(widget.path, value.round());
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Could not save setting.')));
                }
              } finally {
                if (mounted) setState(() => _value = null);
              }
            },
          ),
        ]);
      },
    );
  }
}
